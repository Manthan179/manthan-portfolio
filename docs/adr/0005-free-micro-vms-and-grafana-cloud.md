# 0005: Free micro VMs tried and rejected; monitoring moves to Grafana Cloud

**Status:** accepted · **Date:** 2026-12-06 · **Amends:** ADR 0001

## Context
ADR 0001 planned one Always Free ARM VM (2 OCPU / 12 GB). On launch day Oracle returned
`500 Out of host capacity` for every ARM size (4/24, 2/12, 1/6) in ca-montreal-1, the only
region where this account can get Always Free ARM. Upgrading to Pay As You Go (the usual
workaround) failed: two credit cards were declined, then the payment form locked. The
budget is strictly $0 a month.

## What I tried: two Always Free AMD micro VMs
`VM.Standard.E2.1.Micro`: 1 GB RAM and a burstable 1/8 OCPU each, as a k3s server + agent,
with monitoring storage moved to Grafana Cloud to save memory.

- The cluster came up (both nodes Ready), after a lean k3s config: no traefik, servicelb or
  metrics-server, small API caches, 2 GB swap.
- With the API **audit log** on, its disk writes made the datastore time out (readyz 7–12 s).
  Turning it off brought readyz to 0.5 s. (Also learned: turning *secrets encryption* off
  makes existing secrets unreadable.)
- Installing Argo CD pushed load to 5–8 with CPU steal up to 84%; a component crash-looped.
- Even with Argo CD removed, k3s's control plane alone (~425 MB RSS) kept the server swapping
  (I/O wait 66–90%) and CoreDNS crash-looped.

**Decision:** don't run Kubernetes on the micro VMs. They were destroyed; Terraform keeps them
behind `micro_count` (default 0).

## What stays
- **Monitoring storage and dashboards in Grafana Cloud** (free tier, hosted in Canada):
  Alloy in the cluster scrapes and ships; kube-state-metrics is filtered to four series.
  Three tokens with separate scopes (write metrics+logs / read metrics / operator rules).
  The self-hosted Prometheus/Loki/Grafana apps stay in `lab/gitops/apps-selfhosted/` for the
  local lab.
- The target is still the Always Free ARM node, retried automatically (ADR 0006).

## Consequences
- $0 a month. The live demo waits for Oracle capacity; the site says so plainly and shows a
  labelled recording from the local lab.
- Interview story: sizing a control plane against real limits, and choosing not to ship a
  lab that falls over.

## Update (2026-12-06, evening): the free ARM allowance is now 2 OCPU / 12 GB
Oracle's Always Free page now reads: "All tenancies get the first 1,500 OCPU hours and 9,000
GB hours per month for free for VM instances using the VM.Standard.A1.Flex shape... For Always
Free tenancies, this is equivalent to 2 OCPUs and 12 GB of memory." (Blogs date the change to
June 2026; it was 4 / 24.) The lab was first sized for 4 / 24, which would have been half
billable. Terraform now rejects more than 2 OCPU / 12 GB, and the provision workflow asks for
2/12, then 1/6. 12 GB still fits k3s, Argo CD and Alloy comfortably.
Source: https://docs.oracle.com/en-us/iaas/Content/FreeTier/resourceref.htm
