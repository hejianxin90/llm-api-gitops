#!/usr/bin/env bash

set -euo pipefail

echo "Deleting notification test Applications..."

kubectl delete -f tests/k8s/applications.yaml \
  --ignore-not-found=true \
  --wait=true

echo "Deleting notification test Namespace..."

kubectl delete -f tests/k8s/namespace.yaml \
  --ignore-not-found=true \
  --wait=true

echo "Deleting notification test AppProject..."

kubectl delete -f argocd/notifications/notification-lab-project.yaml \
  --ignore-not-found=true \
  --wait=true

echo "Notification lab cleanup completed."