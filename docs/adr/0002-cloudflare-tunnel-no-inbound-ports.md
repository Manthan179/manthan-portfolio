# 0002: Public traffic enters through a Cloudflare Tunnel; no inbound web ports

**Status:** accepted · **Date:** 2026-12-06

## Context
The API and Grafana must be reachable from the internet. Opening ports 80/443 on the server means an ingress controller, certificates and a public attack surface on a personal server.

## Decision
A `cloudflared` Deployment in the cluster opens an **outbound** tunnel to Cloudflare. Terraform manages the tunnel, its hostname-to-service routing and the DNS records. The cloud firewall allows **only SSH, only from my IP**.

## Consequences
- No ingress controller, no cert-manager, no open web ports. TLS and DDoS protection happen at Cloudflare's edge.
- A Cloudflare rate-limit rule protects the chaos endpoint before traffic reaches the cluster.
- Dependency on Cloudflare. If the tunnel breaks, Prometheus inside the cluster can't see it, so an outside-in synthetic check runs from GitHub Actions every 15 minutes.
- The tunnel token is a secret: Terraform outputs it as sensitive, Ansible stores it as a Kubernetes Secret, and it's never committed.
