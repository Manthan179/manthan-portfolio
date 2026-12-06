# manthanprajapati.com

Portfolio of **Manthan Prajapati**, DevOps / SRE engineer in Montreal, together with the live Kubernetes lab it runs on.

**Site:** https://manthanprajapati.com · **Contact:** manthan7393@gmail.com · [LinkedIn](https://www.linkedin.com/in/manthanprajapati17)

> Recruiters: the site has the 30-second version. This README is for engineers who want to see how it's built.

---

## What this repository is

The portfolio's lab panel calls a small API (`pulse`) built to run on a **k3s** cluster on Oracle Cloud's Always Free ARM server. **Status:** Oracle has no free ARM capacity in my region yet, so a [GitHub Actions job](.github/workflows/provision.yml) asks every 30 minutes and the server configures itself when created ([ADR 0006](docs/adr/0006-ci-provisioning-and-self-configuring-node.md)). Until then the site's panel is an interactive demo that replays a real run recorded from the lab ([`site/src/data/demo-recording.json`](site/src/data/demo-recording.json)), labelled as a demo. I tried the free 1 GB micro VMs first; Kubernetes didn't fit ([ADR 0005](docs/adr/0005-free-micro-vms-and-grafana-cloud.md)). Visitors can delete one of its pods and watch Kubernetes replace it, timed live. Everything that makes that work is in this repository:

| Layer | Tooling | Path |
|---|---|---|
| Infrastructure | **Terraform**: Oracle network, firewall, ARM VM (self-configuring via cloud-init); Cloudflare tunnel, DNS, rate limit. Separate root for budgets, cost guard and IAM | [`lab/infra`](lab/infra) |
| Server configuration | **Ansible**: hardening, k3s, secrets, hand-over to Argo CD | [`lab/ansible`](lab/ansible) |
| Application | **Python / FastAPI** with Prometheus metrics, JSON logs and tests | [`lab/app`](lab/app) |
| Packaging | **Helm** chart: RBAC, PodDisruptionBudget, NetworkPolicy, probes, ServiceMonitor, SLO rules | [`lab/chart/pulse`](lab/chart/pulse) |
| Delivery | **GitHub Actions**: CI, image build, Trivy scan, SBOM, scheduled provisioning, cost guard; **Argo CD** (configured, not synced yet: it starts with the always-on server): GitOps, app of apps | [`.github/workflows`](.github/workflows), [`lab/gitops`](lab/gitops) |
| Observability | **Grafana Alloy → Grafana Cloud** (Prometheus metrics, Loki logs, public dashboard); SLO and burn-rate rules. Self-hosted Prometheus/Loki/Grafana for the local lab | [`lab/monitoring`](lab/monitoring) |
| Site | **Astro**, static on GitHub Pages | [`site`](site) |

```
Visitor ──► GitHub Pages (static site)
   │
   └─► Cloudflare (DNS, TLS, rate limit) ──► outbound tunnel ──► k3s on Oracle free ARM VM
                                                                  ├─ pulse API ×3
                                                                  ├─ Alloy ──► Grafana Cloud (metrics, logs, dashboard)
                                                                  └─ Argo CD ◄── git (this repo)
GitHub Actions: test → lint → scan → build (amd64 + arm64) → push GHCR → commit new tag → Argo CD rolls out
```

## Design decisions

The full reasoning is in [`docs/adr`](docs/adr). The short version:

- **Deploy = git commit.** CI never holds cluster credentials. Argo CD pulls. Rollback is `git revert`. ([ADR 0003](docs/adr/0003-gitops-deploy-by-commit.md))
- **No inbound web ports.** A Cloudflare Tunnel connects outward; the firewall allows SSH from one IP only. ([ADR 0002](docs/adr/0002-cloudflare-tunnel-no-inbound-ports.md))
- **The site doesn't depend on the lab.** It's static on GitHub Pages and shows a clear offline state if the cluster is down. ([ADR 0004](docs/adr/0004-static-site-outside-the-cluster.md))
- **$0 a month,** on Oracle's Always Free tier and Grafana Cloud's free tier, with budget alerts at $1/$5 and a [cost guard](.github/workflows/cost-guard.yml) that stops all servers at $5. ([ADR 0001](docs/adr/0001-k3s-on-oracle-free-tier.md), [ADR 0005](docs/adr/0005-free-micro-vms-and-grafana-cloud.md))

## SLO

99.5 % of requests succeed over 7 days, and p95 latency stays under 300 ms. Alerts use multi-window burn rates (fast burn: 14.4× over 1 h and 5 m; slow burn: 6× over 6 h and 1 h). Each alert links to the [runbook](docs/runbooks/pulse.md). A [game day](docs/postmortems/2026-12-06-gameday-missing-rolebinding.md) checked that they fire, and found three bugs.

## Run it locally

Needs Docker, kind, kubectl and helm.

```bash
./scripts/local-lab.sh                                    # kind cluster + full monitoring stack + pulse
kubectl -n pulse port-forward svc/pulse 8080:80
cd site && npm ci && npm run dev                          # then open http://localhost:4321/?api=http://localhost:8080
```

To deploy the real thing, follow [`docs/SETUP.md`](docs/SETUP.md).

## What I'd do next

- Move to the 2-core / 12 GB ARM node when Oracle has capacity (`arm_enabled = true`), and bring monitoring back in-cluster.
- Argo CD Image Updater or Renovate instead of the CI commit, to compare approaches.
- OpenTelemetry tracing into Grafana Tempo.
- Repeat the [first game day](docs/postmortems/2026-12-06-gameday-missing-rolebinding.md) on the real server, and add one per alert.
