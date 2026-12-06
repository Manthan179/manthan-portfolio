# 0001: Run the lab on k3s, on Oracle Cloud's always-free ARM tier

**Status:** accepted, sizing superseded by [ADR 0005](0005-free-micro-vms-and-grafana-cloud.md) · **Date:** 2026-12-06

## Context
The portfolio has to show Kubernetes and observability working live, for $0 or close to it, for months. Managed Kubernetes (EKS, GKE, AKS) charges for the control plane or the nodes. A cluster on a laptop isn't reachable from the internet and sleeps.

## Decision
One Oracle Cloud **VM.Standard.A1.Flex** (4 ARM cores, 24 GB RAM, 100 GB disk), which is inside the always-free allowance, running **k3s**, a CNCF-certified Kubernetes distribution packaged as one binary.

## Consequences
- $0 a month. Enough memory for Prometheus, Loki, Grafana and Argo CD side by side.
- **Single node = single point of failure.** Pods self-heal; the node doesn't. Accepted for a demo; the site degrades gracefully (ADR 0004).
- Images must be built for **arm64** (multi-arch build in CI).
- Oracle's free ARM capacity is sometimes exhausted in a region. Creating the VM may need retries.
- A Terraform budget alert emails at the first dollar of spend, in case a change ever leaves the free tier.

## Alternatives considered
- **AWS (t4g.small or EKS):** closest to the job market, but roughly CA$20–30/month at minimum after free credits.
- **Hetzner VM:** about CA$7/month, reliable, but not free and no Canadian region.
