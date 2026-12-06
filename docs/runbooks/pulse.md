# Runbook: pulse API

Linked from every alert. Goal: restore service first, understand later.

**Quick look**
```bash
kubectl -n pulse get pods -o wide
kubectl -n pulse describe deploy pulse
kubectl -n pulse logs -l app.kubernetes.io/name=pulse --tail=100
kubectl -n argocd get applications     # anything OutOfSync or Degraded?
```
Grafana → "pulse: live service health" shows traffic, errors, latency, pod lifecycle and logs on one screen.

## Fast burn
*PulseErrorBudgetFastBurn: more than 7.2 % of requests failing over both the last hour and the last 5 minutes. At this rate the 7-day budget is gone in about 12 hours.*
1. Was there a deploy in the last hour? Check `git log lab/chart/pulse/values.yaml`. If so, `git revert` that commit and let Argo CD roll back (about 3 minutes). Or, for speed: `argocd app rollback pulse`.
2. Which route is failing? Run `sum by (route, status) (rate(pulse_http_requests_total{status=~"5.."}[5m]))`.
3. `/api/pods` or `/api/chaos` returning 503 → the pod can't reach the Kubernetes API. Check the RBAC objects and the node's iptables rules (see the Ansible `base` role).
4. `/api/slo` returning 503 → Prometheus is down or unreachable. Check `kubectl -n monitoring get pods`.

## Slow burn
*PulseErrorBudgetSlowBurn: 3 % of requests failing over 6 hours.* Not urgent. Find the failing route (query above) and look at the logs in Loki: `{namespace="pulse"} | json | status >= 500`.

## Latency
*PulseLatencyHigh: p95 above 300 ms for 10 minutes.*
1. Check CPU and memory per pod on the dashboard. Is a pod throttled or near its 192 Mi limit?
2. Check node pressure: `kubectl describe node | grep -A5 Conditions`.
3. `/api/slo` calls Prometheus. If Prometheus is slow, that route is slow (it's cached for 15 s).

## Replicas
*PulseReplicasMissing: fewer than 2 replicas available for 5 minutes. Self-healing isn't working.*
1. `kubectl -n pulse get events --sort-by=.lastTimestamp | tail -20`
2. `ImagePullBackOff` → was the tag pushed to GHCR? Check the release workflow run.
3. `Pending` → node out of resources, or a disk-pressure taint. Check `kubectl describe node`.
4. `CrashLoopBackOff` → read the logs of the previous container: `kubectl -n pulse logs <pod> --previous`.

## Whole lab offline (synthetic check fails)
1. Can I SSH in? If not, check the instance in the Oracle console (stopped? reclaimed?).
2. `sudo systemctl status k3s`, then `kubectl -n cloudflared get pods`. Is the tunnel connected?
3. Check the Cloudflare dashboard for the tunnel's health.
The public site keeps working and shows an offline message. That's by design (ADR 0004).

## "Delete a pod" refusals (expected, not incidents)
`pulse_chaos_refused_total{reason=...}` counts them:
- `visitor_cooldown`: the same visitor pressed again within 30 s.
- `global_cooldown`: another delete happened in the last 15 s (the shared `pulse-chaos` Lease).
- `not_healthy`: a pod is still recovering, or fewer than 3 are Ready.
- `unknown_pod`: the named pod isn't part of the Deployment.

A steady climb in `global_cooldown` means many visitors at once; that's fine. A climb in `not_healthy` that lasts minutes means pods aren't coming back. Go to [Replicas](#replicas).
