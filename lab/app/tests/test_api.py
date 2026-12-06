from datetime import UTC, datetime

import pytest
from fastapi.testclient import TestClient

from pulse import main
from pulse.kube import KubeError, summarize


class FakeKube:
    def __init__(self, pods, fail=False):
        self.pods, self.fail, self.deleted = pods, fail, []

    async def list_pods(self, selector):
        if self.fail:
            raise KubeError("down")
        return self.pods

    async def delete_pod(self, name):
        self.deleted.append(name)

    async def close(self):
        pass


def pod(name, ready=True, terminating=False):
    return {
        "name": name,
        "phase": "Running",
        "ready": ready,
        "terminating": terminating,
        "restarts": 0,
        "node": "n1",
        "age_seconds": 10,
    }


@pytest.fixture
def client():
    main._last_kill = 0.0
    with TestClient(main.app) as c:
        yield c


def test_health_and_status(client):
    assert client.get("/healthz").json() == {"ok": True}
    body = client.get("/api/status").json()
    assert {"version", "commit", "served_by", "uptime_seconds"} <= body.keys()


def test_metrics_count_requests(client):
    client.get("/api/status")
    text = client.get("/metrics").text
    assert 'pulse_http_requests_total{method="GET",route="/api/status",status="200"}' in text


def test_kill_pod_deletes_another_replica(client, monkeypatch):
    monkeypatch.setattr(main, "POD_NAME", "a")
    kube = FakeKube([pod("a"), pod("b"), pod("c")])
    client.app.state.kube = kube
    r = client.post("/api/chaos/kill-pod")
    assert r.status_code == 200
    assert kube.deleted and kube.deleted[0] in {"b", "c"}


def test_kill_pod_refused_while_recovering(client):
    client.app.state.kube = FakeKube([pod("a"), pod("b", ready=False)])
    assert client.post("/api/chaos/kill-pod").status_code == 409


def test_kill_pod_cooldown(client):
    client.app.state.kube = FakeKube([pod("a"), pod("b"), pod("c")])
    assert client.post("/api/chaos/kill-pod").status_code == 200
    assert client.post("/api/chaos/kill-pod").status_code == 429


def test_pods_503_when_cluster_down(client):
    client.app.state.kube = FakeKube([], fail=True)
    assert client.get("/api/pods").status_code == 503


def test_summarize_pod():
    raw = {
        "metadata": {"name": "p1", "creationTimestamp": datetime.now(UTC).isoformat()},
        "spec": {"nodeName": "n1"},
        "status": {
            "phase": "Running",
            "conditions": [{"type": "Ready", "status": "True"}],
            "containerStatuses": [{"restartCount": 2}],
        },
    }
    s = summarize(raw)
    assert s["ready"] and s["restarts"] == 2 and not s["terminating"]


def test_kill_specific_pod(client):
    kube = FakeKube([pod("a"), pod("b"), pod("c")])
    client.app.state.kube = kube
    assert client.post("/api/chaos/kill-pod?name=c").json()["killed"] == "c"
    assert kube.deleted == ["c"]


def test_kill_unknown_pod_refused(client):
    kube = FakeKube([pod("a"), pod("b")])
    client.app.state.kube = kube
    assert client.post("/api/chaos/kill-pod?name=kube-apiserver").status_code == 404
    assert kube.deleted == []
