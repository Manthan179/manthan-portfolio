"""Minimal client for the Kubernetes API, using the pod's ServiceAccount.

Only two calls are needed (list and delete pods in our own namespace), so a
few lines of httpx replace the full kubernetes client library.
"""

from __future__ import annotations

import os
from datetime import UTC, datetime
from pathlib import Path

import httpx

SA_DIR = Path("/var/run/secrets/kubernetes.io/serviceaccount")


class KubeError(Exception):
    pass


class KubeClient:
    def __init__(self, base_url: str, namespace: str, token: str | None, ca: str | bool):
        self.namespace = namespace
        headers = {"Authorization": f"Bearer {token}"} if token else {}
        self._http = httpx.AsyncClient(base_url=base_url, headers=headers, verify=ca, timeout=3.0)

    @classmethod
    def from_env(cls) -> KubeClient:
        host = os.getenv("KUBERNETES_SERVICE_HOST")
        if host and SA_DIR.exists():
            port = os.getenv("KUBERNETES_SERVICE_PORT", "443")
            return cls(
                f"https://{host}:{port}",
                (SA_DIR / "namespace").read_text().strip(),
                (SA_DIR / "token").read_text().strip(),
                str(SA_DIR / "ca.crt"),
            )
        # Local development: `kubectl proxy` on 8001.
        return cls(os.getenv("KUBE_API", "http://127.0.0.1:8001"), os.getenv("NAMESPACE", "pulse"), None, False)

    async def close(self) -> None:
        await self._http.aclose()

    async def list_pods(self, label_selector: str) -> list[dict]:
        try:
            r = await self._http.get(f"/api/v1/namespaces/{self.namespace}/pods", params={"labelSelector": label_selector})
            r.raise_for_status()
        except httpx.HTTPError as e:
            raise KubeError(str(e)) from e
        return [summarize(p) for p in r.json().get("items", [])]

    async def delete_pod(self, name: str) -> None:
        try:
            r = await self._http.delete(f"/api/v1/namespaces/{self.namespace}/pods/{name}")
            r.raise_for_status()
        except httpx.HTTPError as e:
            raise KubeError(str(e)) from e


def summarize(pod: dict) -> dict:
    meta, spec, status = pod["metadata"], pod.get("spec", {}), pod.get("status", {})
    conditions = {c["type"]: c["status"] for c in status.get("conditions", [])}
    containers = status.get("containerStatuses", [])
    created = datetime.fromisoformat(meta["creationTimestamp"].replace("Z", "+00:00"))
    return {
        "name": meta["name"],
        "phase": status.get("phase", "Unknown"),
        "ready": conditions.get("Ready") == "True",
        "terminating": "deletionTimestamp" in meta,
        "restarts": sum(c.get("restartCount", 0) for c in containers),
        "node": spec.get("nodeName"),
        "age_seconds": int((datetime.now(UTC) - created).total_seconds()),
    }
