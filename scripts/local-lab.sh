#!/usr/bin/env bash
# Run the whole lab on your laptop with kind: same chart, same monitoring values.
# Argo CD is skipped here (it needs the public repo); Helm installs directly.
set -euo pipefail
cd "$(dirname "$0")/.."
CLUSTER=portfolio-lab

kind get clusters | grep -qx "$CLUSTER" || kind create cluster --name "$CLUSTER" --wait 120s
kubectl config use-context "kind-$CLUSTER"

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null
helm repo add grafana https://grafana.github.io/helm-charts >/dev/null
helm repo update >/dev/null

kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl -n monitoring create secret generic grafana-admin --from-literal=admin-user=admin \
  --from-literal=admin-password=local-only --dry-run=client -o yaml | kubectl apply -f -
kubectl -n monitoring create secret generic alertmanager-smtp --from-literal=password=unused \
  --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack --version 94.5.0 \
  -n monitoring -f lab/monitoring/kube-prometheus-stack.yaml \
  --set prometheus-node-exporter.hostRootFsMount.enabled=false --wait --timeout 10m
helm upgrade --install loki grafana/loki --version 7.7.0 -n monitoring -f lab/monitoring/loki.yaml --wait --timeout 10m
helm upgrade --install alloy grafana/alloy --version 1.16.0 -n monitoring -f lab/monitoring/alloy.yaml --wait
kubectl apply -k lab/gitops/dashboards -n monitoring

docker build -q -t ghcr.io/manthan179/pulse:local lab/app
kind load docker-image ghcr.io/manthan179/pulse:local --name "$CLUSTER"
kubectl label namespace monitoring kubernetes.io/metadata.name=monitoring --overwrite >/dev/null
helm upgrade --install pulse lab/chart/pulse -n pulse --create-namespace \
  --set image.tag=local --set image.commit="$(git rev-parse --short HEAD 2>/dev/null || echo local)" --wait

echo
echo "Ready. In two terminals:"
echo "  kubectl -n pulse port-forward svc/pulse 8080:80"
echo "  kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80"
