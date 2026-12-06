"""pulse: the small API behind the "Live" panel of the portfolio.

It reports which version is deployed, the state of its own pods, live SLO
numbers read from Prometheus, and lets a visitor delete one of its pods to
watch Kubernetes replace it.
"""

from __future__ import annotations

import asyncio
import logging
import os
import random
import time
from contextlib import asynccontextmanager
from datetime import UTC, datetime

import httpx
from fastapi import FastAPI, HTTPException, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from .kube import KubeClient, KubeError
from .logging_setup import configure_logging

log = logging.getLogger("pulse")

VERSION = os.getenv("APP_VERSION", "dev")
COMMIT = os.getenv("APP_COMMIT", "local")
POD_NAME = os.getenv("POD_NAME", "local")
NODE_NAME = os.getenv("NODE_NAME", "local")
APP_LABEL = os.getenv("APP_LABEL", "app.kubernetes.io/name=pulse")
PROMETHEUS_URL = os.getenv("PROMETHEUS_URL", "")
# Optional basic auth for a hosted Prometheus (Grafana Cloud): read-only token.
PROMETHEUS_USER = os.getenv("PROMETHEUS_USER", "")
PROMETHEUS_TOKEN = os.getenv("PROMETHEUS_TOKEN", "")
ALLOWED_ORIGINS = [o for o in os.getenv("ALLOWED_ORIGINS", "*").split(",") if o]
CHAOS_COOLDOWN_S = int(os.getenv("CHAOS_COOLDOWN_S", "15"))  # cluster-wide, via a Lease
VISITOR_COOLDOWN_S = int(os.getenv("VISITOR_COOLDOWN_S", "30"))  # per visitor IP, per replica
MIN_READY = 2  # pods that must still be serving after a delete
STARTED_AT = time.time()

REQUESTS = Counter("pulse_http_requests_total", "HTTP requests", ["method", "route", "status"])
LATENCY = Histogram(
    "pulse_http_request_duration_seconds",
    "HTTP request latency",
    ["method", "route"],
    buckets=(0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5),
)
CHAOS_KILLS = Counter("pulse_chaos_pod_kills_total", "Pods deleted from the Kill a pod button")
CHAOS_REFUSED = Counter("pulse_chaos_refused_total", "Kill a pod requests refused", ["reason"])

# Per-visitor memory (per replica). The cluster-wide guard is the Lease in kill_pod.
_visitor_last: dict[str, float] = {}
_slo_cache: dict = {"at": 0.0, "data": None}


@asynccontextmanager
async def lifespan(app: FastAPI):
    configure_logging()
    app.state.kube = KubeClient.from_env()
    auth = (PROMETHEUS_USER, PROMETHEUS_TOKEN) if PROMETHEUS_USER and PROMETHEUS_TOKEN else None
    app.state.http = httpx.AsyncClient(timeout=4.0, auth=auth)
    log.info("started", extra={"version": VERSION, "commit": COMMIT, "pod": POD_NAME})
    yield
    await app.state.http.aclose()
    await app.state.kube.close()


app = FastAPI(title="pulse", version=VERSION, lifespan=lifespan, docs_url="/api/docs")
app.add_middleware(
    CORSMiddleware,
    allow_origins=ALLOWED_ORIGINS,
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type"],
)


@app.middleware("http")
async def observe(request: Request, call_next):
    start = time.perf_counter()
    status = 500
    try:
        response = await call_next(request)
        status = response.status_code
        return response
    finally:
        route = request.scope.get("route")
        path = getattr(route, "path", "unmatched")
        elapsed = time.perf_counter() - start
        if path not in ("/metrics", "/healthz", "/readyz"):
            REQUESTS.labels(request.method, path, str(status)).inc()
            LATENCY.labels(request.method, path).observe(elapsed)
            log.info(
                "request",
                extra={"method": request.method, "route": path, "status": status, "duration_ms": round(elapsed * 1000, 1)},
            )


@app.get("/healthz")
async def healthz():
    return {"ok": True}


@app.get("/readyz")
async def readyz():
    return {"ok": True}


@app.get("/metrics")
async def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api/status")
async def status():
    return {
        "version": VERSION,
        "commit": COMMIT,
        "served_by": {"pod": POD_NAME, "node": NODE_NAME},
        "started_at": datetime.fromtimestamp(STARTED_AT, UTC).isoformat(),
        "uptime_seconds": int(time.time() - STARTED_AT),
    }


@app.get("/api/pods")
async def pods(request: Request):
    kube: KubeClient = request.app.state.kube
    try:
        items = await kube.list_pods(APP_LABEL)
    except KubeError as e:
        raise HTTPException(503, f"cluster API unavailable: {e}") from e
    return {"served_by": POD_NAME, "pods": items}


@app.post("/api/chaos/kill-pod")
async def kill_pod(request: Request, name: str | None = None):
    """Delete one replica so visitors can watch the Deployment replace it.

    Guards, in order:
    1. per visitor: one delete per VISITOR_COOLDOWN_S (plus Cloudflare's edge rate limit);
    2. health: every replica Ready and at least 3 of them, so a delete never leaves fewer
       than 2 serving and the last ready pod can never be deleted;
    3. cluster-wide: one delete per CHAOS_COOLDOWN_S across all replicas (Kubernetes Lease);
    4. RBAC: the ServiceAccount can only touch pods in this namespace.
    """
    kube: KubeClient = request.app.state.kube
    now = time.time()
    visitor = request.headers.get("cf-connecting-ip") or (request.client.host if request.client else "unknown")
    if now - _visitor_last.get(visitor, 0) < VISITOR_COOLDOWN_S:
        CHAOS_REFUSED.labels("visitor_cooldown").inc()
        wait = int(VISITOR_COOLDOWN_S - (now - _visitor_last[visitor]))
        raise HTTPException(429, f"You just deleted one. Try again in {wait} s.")
    try:
        items = await kube.list_pods(APP_LABEL)
    except KubeError as e:
        raise HTTPException(503, f"cluster API unavailable: {e}") from e

    ready = [p for p in items if p["ready"] and not p["terminating"]]
    if len(ready) < MIN_READY + 1 or len(ready) != len(items):
        CHAOS_REFUSED.labels("not_healthy").inc()
        raise HTTPException(409, "A pod is still recovering. Wait until all pods are Ready.")

    if name is not None:
        # A visitor clicked a specific pod. Only pods of this Deployment can be chosen.
        match = [p for p in items if p["name"] == name]
        if not match:
            CHAOS_REFUSED.labels("unknown_pod").inc()
            raise HTTPException(404, "No such pod in this deployment.")
        victim = match[0]
    else:
        # Prefer a pod other than the one answering, so this response gets back.
        others = [p for p in items if p["name"] != POD_NAME] or items
        victim = random.choice(others)

    try:
        if not await kube.acquire_lease("pulse-chaos", POD_NAME, CHAOS_COOLDOWN_S):
            CHAOS_REFUSED.labels("global_cooldown").inc()
            raise HTTPException(429, "Someone just deleted a pod. Give the cluster a few seconds.")
        await kube.delete_pod(victim["name"])
    except KubeError as e:
        raise HTTPException(503, f"delete failed: {e}") from e
    _visitor_last[visitor] = now
    if len(_visitor_last) > 10_000:  # bound memory
        _visitor_last.clear()
    CHAOS_KILLS.inc()
    log.warning("chaos_kill", extra={"victim": victim["name"], "by": POD_NAME})
    return {"killed": victim["name"], "served_by": POD_NAME}


PROM_QUERIES = {
    # Share of non-5xx responses over 7 days. The SLO target is 99.5 %.
    "availability_7d": 'sum(rate(pulse_http_requests_total{status!~"5.."}[7d])) / sum(rate(pulse_http_requests_total[7d]))',
    "p95_latency_ms_1h": "histogram_quantile(0.95, sum by (le) (rate(pulse_http_request_duration_seconds_bucket[1h]))) * 1000",
    "requests_per_min": "sum(rate(pulse_http_requests_total[5m])) * 60",
    "pod_restarts_24h": 'sum(increase(kube_pod_container_status_restarts_total{namespace="pulse",container="pulse"}[24h]))',
    "chaos_kills_7d": "sum(increase(pulse_chaos_pod_kills_total[7d]))",
}


@app.get("/api/slo")
async def slo(request: Request):
    if not PROMETHEUS_URL:
        raise HTTPException(503, "Prometheus not configured")
    if _slo_cache["data"] and time.time() - _slo_cache["at"] < 15:
        return _slo_cache["data"]
    http: httpx.AsyncClient = request.app.state.http

    async def one(q: str) -> float | None:
        try:
            r = await http.get(f"{PROMETHEUS_URL}/api/v1/query", params={"query": q})
            r.raise_for_status()
            res = r.json()["data"]["result"]
            val = float(res[0]["value"][1]) if res else None
            return None if val is None or val != val else round(val, 5)  # drop NaN
        except (httpx.HTTPError, KeyError, ValueError, IndexError):
            return None

    # The queries run in parallel: run one after another they took ~450 ms at p95,
    # which on its own pushed the service over its 300 ms latency objective.
    values = await asyncio.gather(*(one(q) for q in PROM_QUERIES.values()))
    out: dict = {"target_availability": 0.995, **dict(zip(PROM_QUERIES, values, strict=True))}
    _slo_cache.update(at=time.time(), data=out)
    return out
