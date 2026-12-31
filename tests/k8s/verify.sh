#!/usr/bin/env bash

set -euo pipefail

NAMESPACE="argocd"
CONTROLLER="argocd-notifications-controller"

PASS=0
FAIL=0

pass() {
  echo "PASS: $1"
  PASS=$((PASS + 1))
}

fail() {
  echo "FAIL: $1"
  FAIL=$((FAIL + 1))
}

check_controller() {
  local ready

  ready=$(kubectl get deployment "$CONTROLLER" \
    -n "$NAMESPACE" \
    -o jsonpath='{.status.readyReplicas}')

  if [[ "$ready" == "1" ]]; then
    pass "Notifications Controller Ready"
  else
    fail "Notifications Controller not Ready"
  fi
}

check_application_exists() {
  local app="$1"

  if kubectl get application "$app" -n "$NAMESPACE" >/dev/null 2>&1; then
    pass "Application $app exists"
  else
    fail "Application $app does not exist"
  fi
}

check_success() {
  local phase health

  phase=$(kubectl get application notification-success \
    -n "$NAMESPACE" \
    -o jsonpath='{.status.operationState.phase}')

  health=$(kubectl get application notification-success \
    -n "$NAMESPACE" \
    -o jsonpath='{.status.health.status}')

  if [[ "$phase" == "Succeeded" && "$health" == "Healthy" ]]; then
    pass "Success scenario: Succeeded + Healthy"
  else
    fail "Success scenario: phase=$phase health=$health"
  fi
}

check_failure() {
  local phase

  phase=$(kubectl get application notification-failure \
    -n "$NAMESPACE" \
    -o jsonpath='{.status.operationState.phase}')

  if [[ "$phase" == "Failed" || "$phase" == "Error" ]]; then
    pass "Failure scenario: phase=$phase"
  else
    fail "Failure scenario: phase=$phase"
  fi
}

check_degraded() {
  local health

  health=$(kubectl get application notification-degraded \
    -n "$NAMESPACE" \
    -o jsonpath='{.status.health.status}')

  if [[ "$health" == "Degraded" ]]; then
    pass "Health scenario: Degraded"
  else
    fail "Health scenario: health=$health"
  fi
}

check_logs() {
  local logs

  logs=$(kubectl logs deployment/"$CONTROLLER" \
    -n "$NAMESPACE" \
    --since=30m 2>&1)

  for trigger in \
    "on-sync-succeeded" \
    "on-sync-failed" \
    "on-health-degraded"
  do
    if grep -Fq "Trigger '$trigger' TRIGGERED" <<< "$logs"; then
      pass "Trigger $trigger triggered"
    else
      fail "Trigger $trigger not found in controller logs"
    fi
  done

  local post_count
  post_count=$(grep -c '\[DEBUG\] POST ' <<< "$logs" || true)

  if [[ "$post_count" -ge 3 ]]; then
    pass "At least 3 Webhook POST attempts recorded"
  else
    fail "Expected at least 3 POST attempts, got $post_count"
  fi

  if grep -Eq 'cannot unmarshal string into Go struct field .*retryWait(Max|Min)' <<< "$logs"; then
    fail "Webhook duration parsing error found"
  else
    pass "No retryWait duration parsing error in recent logs"
  fi
}

echo "======================================"
echo "Argo CD Notifications K8s Acceptance"
echo "======================================"

check_controller

check_application_exists notification-success
check_application_exists notification-failure
check_application_exists notification-degraded

check_success
check_failure
check_degraded

check_logs

echo "======================================"
echo "PASS: $PASS"
echo "FAIL: $FAIL"
echo "======================================"

if [[ "$FAIL" -gt 0 ]]; then
  exit 1
fi