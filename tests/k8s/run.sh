#!/usr/bin/env bash

set -euo pipefail

echo "======================================"
echo "Preparing notification lab"
echo "======================================"

kubectl apply -f tests/k8s/namespace.yaml
kubectl apply -f argocd/notifications/notification-lab-project.yaml
kubectl apply -f tests/k8s/applications.yaml

echo
echo "Applications submitted."

echo "Waiting for success scenario..."

for i in $(seq 1 60); do
  phase=$(kubectl get application notification-success \
    -n argocd \
    -o jsonpath='{.status.operationState.phase}' 2>/dev/null || true)

  health=$(kubectl get application notification-success \
    -n argocd \
    -o jsonpath='{.status.health.status}' 2>/dev/null || true)

  if [[ "$phase" == "Succeeded" && "$health" == "Healthy" ]]; then
    break
  fi

  sleep 5
done

echo "Waiting for failure scenario..."

for i in $(seq 1 60); do
  phase=$(kubectl get application notification-failure \
    -n argocd \
    -o jsonpath='{.status.operationState.phase}' 2>/dev/null || true)

  if [[ "$phase" == "Failed" || "$phase" == "Error" ]]; then
    break
  fi

  sleep 5
done

echo "Waiting for degraded scenario..."

for i in $(seq 1 60); do
  health=$(kubectl get application notification-degraded \
    -n argocd \
    -o jsonpath='{.status.health.status}' 2>/dev/null || true)

  if [[ "$health" == "Degraded" ]]; then
    break
  fi

  sleep 5
done

echo
echo "Running acceptance checks..."

./tests/k8s/verify.sh