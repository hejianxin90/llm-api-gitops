#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="argocd"
APPSET="notification-lab-set"
RESOURCE_NAMESPACE="notification-lab"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

pass() {
  echo "PASS: $1"
}

kubectl get applicationset "$APPSET" -n "$NAMESPACE" >/dev/null   || fail "ApplicationSet 不存在"
pass "ApplicationSet 存在"

for app in lab-dev lab-test; do
  kubectl get application "$app" -n "$NAMESPACE" >/dev/null     || fail "Application $app 不存在"

  sync_status=$(kubectl get application "$app" -n "$NAMESPACE"     -o jsonpath='{.status.sync.status}')
  health_status=$(kubectl get application "$app" -n "$NAMESPACE"     -o jsonpath='{.status.health.status}')

  [[ "$sync_status" == "Synced" ]]     || fail "$app Sync 状态不是 Synced：$sync_status"
  [[ "$health_status" == "Healthy" ]]     || fail "$app Health 状态不是 Healthy：$health_status"

  pass "$app Synced 且 Healthy"
done

kubectl get configmap applicationset-demo-dev   -n "$RESOURCE_NAMESPACE" >/dev/null   || fail "dev ConfigMap 不存在"
kubectl get configmap applicationset-demo-test   -n "$RESOURCE_NAMESPACE" >/dev/null   || fail "test ConfigMap 不存在"

dev_env=$(kubectl get configmap applicationset-demo-dev   -n "$RESOURCE_NAMESPACE" -o jsonpath='{.data.environment}')
test_env=$(kubectl get configmap applicationset-demo-test   -n "$RESOURCE_NAMESPACE" -o jsonpath='{.data.environment}')

[[ "$dev_env" == "dev" ]] || fail "dev ConfigMap environment 不正确"
[[ "$test_env" == "test" ]] || fail "test ConfigMap environment 不正确"

pass "两个环境的 ConfigMap 内容正确"
echo "ApplicationSet Kubernetes 验收通过"