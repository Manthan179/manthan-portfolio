# Self-hosted monitoring apps

Prometheus/Alertmanager/Grafana (kube-prometheus-stack), Loki and the dashboard
ConfigMap. Used by `scripts/local-lab.sh` and by a cluster with enough memory
(the optional 2 OCPU / 12 GB ARM node). The live free-tier cluster (two 1 GB
nodes) sends metrics and logs to Grafana Cloud instead: see `../apps/`.

To use them, point the root Application at this folder as well, and set the
pulse app back to the in-cluster Prometheus (no `prometheusAuthSecret`).
