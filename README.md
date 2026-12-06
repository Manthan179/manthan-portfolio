# manthanprajapati.dev

Portfolio of **Manthan Prajapati**, DevOps / SRE engineer in Montreal, together with the live Kubernetes lab it runs on.

**Site:** https://manthanprajapati.dev · **Live dashboard:** https://grafana.manthanprajapati.dev · **Contact:** manthan7393@gmail.com · [LinkedIn](https://www.linkedin.com/in/manthanprajapati17)

> Recruiters: the site has the 30-second version. This README is for engineers who want to see how it's built.

---

## What this repository is

The portfolio's **Live** panel calls a small API (`pulse`) running on a **k3s** cluster on one free Oracle Cloud ARM server. Visitors can delete one of its pods and watch Kubernetes replace it, timed live. Everything that makes that work is in this repository:

| Layer | Tooling | Path |
|---|---|---|
| Infrastructure | **Terraform**: Oracle Cloud network, firewall, VM and budget alert; Cloudflare tunnel, DNS and rate limit | [`lab/infra/terraform`](lab/infra/terraform) |
| Server configuration | **Ansible**: hardening, k3s, secrets, hand-over to Argo CD | [`lab/ansible`](lab/ansible) |
| Application | **Python / FastAPI** with Prometheus metrics, JSON logs and tests | [`lab/app`](lab/app) |
| Packaging | **Helm** chart: RBAC, PodDisruptionBudget, NetworkPolicy, probes, ServiceMonitor, SLO rules | [`lab/chart/pulse`](lab/chart/pulse) |
| Delivery | **GitHub Actions**: CI, image build, Trivy scan, SBOM; **Argo CD**: GitOps, app of apps | [`.github/workflows`](.github/workflows), [`lab/gitops`](lab/gitops) |
| Observability | **Prometheus, Alertmanager, Grafana, Loki, Alloy**: SLO, burn-rate alerts, public dashboard | [`lab/monitoring`](lab/monitoring) |
| Site | **Astro**, static on GitHub Pages | [`site`](site) |

```
Visitor ──► GitHub Pages (static site)
   │
   └─► Cloudflare (DNS, TLS, rate limit) ──► outbound tunnel ──► k3s on Oracle Cloud
                                                                  ├─ pulse API ×3
                                                                  ├─ Prometheus · Alertmanager · Grafana
                                                                  ├─ Loki ◄─ Alloy
                                                                  └─ Argo CD ◄── git (this repo)
GitHub Actions: test → lint → scan → build (amd64 + arm64) → push GHCR → commit new tag → Argo CD rolls out
```

## Design decisions

The full reasoning is in [`docs/adr`](docs/adr). The short version:

- **Deploy = git commit.** CI never holds cluster credentials. Argo CD pulls. Rollback is `git revert`. ([ADR 0003](docs/adr/0003-gitops-deploy-by-commit.md))
- **No inbound web ports.** A Cloudflare Tunnel connects outward; the firewall allows SSH from one IP only. ([ADR 0002](docs/adr/0002-cloudflare-tunnel-no-inbound-ports.md))
- **The site doesn't depend on the lab.** It's static on GitHub Pages and shows a clear offline state if the cluster is down. ([ADR 0004](docs/adr/0004-static-site-outside-the-cluster.md))
- **$0 a month,** on Oracle's always-free ARM tier, with a Terraform-managed budget alert at the first dollar. ([ADR 0001](docs/adr/0001-k3s-on-oracle-free-tier.md))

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

- A second node in another availability domain (the free tier allows splitting 4 cores into 2 × 2).
- Argo CD Image Updater or Renovate instead of the CI commit, to compare approaches.
- OpenTelemetry tracing into Grafana Tempo.
- Repeat the [first game day](docs/postmortems/2026-12-06-gameday-missing-rolebinding.md) on the real server, and add one per alert.
