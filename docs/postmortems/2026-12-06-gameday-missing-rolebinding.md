# Postmortem: API lost permission to read its pods (planned game day)

**Date:** 2026-12-06 · **Where:** local copy of the lab (kind on a laptop), same chart and monitoring values as production
**Type:** planned game day (a fault injected on purpose to test detection and response)
**Duration of impact:** 16:44:47 → 16:52:52 UTC (8 min 5 s) · **Impact:** about 50 % of requests failed (every `/api/pods` call returned 503); `/api/status` kept working
**Detected by:** `PulseErrorBudgetFastBurn`, firing 3 min after the fault

Blameless. Facts first, then causes, then actions.

## What was tested
Does the SLO alerting notice a realistic misconfiguration (a RoleBinding removed by a bad change), how fast, and does it clear cleanly after the fix?

## Timeline (UTC)
| Time | What happened |
|---|---|
| 16:43:14 | `PulseLatencyHigh` already **pending** before any fault (see finding 2) |
| 16:43:47 | Steady traffic started (2 requests every 0.5 s) |
| 16:44:47 | **Fault:** `kubectl -n pulse delete rolebinding pulse`. The API can no longer list pods; `/api/pods` returns 503 |
| 16:45:14 | `PulseErrorBudgetSlowBurn` pending |
| 16:45:44 | `PulseErrorBudgetFastBurn` pending (error ratio ~50 %, threshold 7.2 % over 1 h and 5 m) |
| 16:47:44 | **`PulseErrorBudgetFastBurn` firing**, received by Alertmanager (2 min `for`) |
| 16:52:50 | **Fix:** `helm upgrade` restores the RoleBinding (in production, Argo CD `selfHeal` would restore it on its own) |
| 16:52:52 | `/api/pods` returns 200 again |
| 16:57:14 | Fast-burn alert resolves, once the 5-minute window no longer holds errors |
| 17:00:14 | **`PulseErrorBudgetSlowBurn` fires, 7 min after the fix** (see finding 3) |
| 17:14:44 | Slow-burn alert resolves |

## Root cause (of the injected fault)
The API reads pod state through the Kubernetes API with its own ServiceAccount. Without the RoleBinding, every list call is denied (403), and the API correctly returns 503 to callers.

## Findings
1. **Detection worked.** Fault → page in 3 minutes, as designed (2 min of evaluation plus a 2 min `for`). The alert reached Alertmanager. Email delivery wasn't tested (no SMTP credentials locally).
2. **A real latency bug, caught before the fault.** `/api/slo` ran its 5 Prometheus queries one after another: p95 **458 ms** vs under 50 ms for every other route. With light traffic, that one route pushed the service over its 300 ms objective. **Fixed:** queries now run in parallel; uncached calls take 90–160 ms.
3. **The slow-burn alert fired after the incident was over**, because its 6-hour window remembers the errors. That's how multi-window burn rates behave. It's a ticket, not a page, but the email arrives when there's nothing left to do.
4. **The inhibition rule could never fire.** It matched page → ticket on `equal: [alertname]`, but the page and the ticket have different names. **Fixed:** explicit source and target matchers.
5. **Slow pod start on a starved node.** During a follow-up run, the laptop's Docker VM was at 88 % CPU; a replacement pod took ~30 s to become Ready, and the liveness probe was already failing while Python booted. **Fixed:** added a `startupProbe` (up to 60 s) so liveness can't restart a pod that's only slow to start.

## What went well
- The service degraded instead of failing completely: `/api/status` kept answering, and the site would have shown a clear state.
- The runbook's *Fast burn* section pointed straight at the cause ("503 on `/api/pods` → RBAC").

## What went badly
- The latency alert was already pending before the test. Nobody would have trusted it in a real incident.
- No production-like email test.

## Action items
| Action | Type | Status |
|---|---|---|
| Run `/api/slo` queries in parallel | prevent | done |
| Fix the inhibition rules | detect (less noise) | done |
| Add a `startupProbe` | prevent | done |
| Repeat this game day on the real server, with email delivery | detect | to do after deploy |
| Consider routing the slow-burn ticket to a daily digest instead of email | detect (less noise) | open |
