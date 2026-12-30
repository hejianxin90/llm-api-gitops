#!/usr/bin/env bash
set -euo pipefail

PROJECT="llm-api-project"
APPLICATION="llm-api"
ARGOCD_NAMESPACE="argocd"
APP_NAMESPACE="llm-api"
EXPECTED_REPO="https://github.com/hejianxin90/llm-api-gitops.git"
EXPECTED_SERVER="https://kubernetes.default.svc"

pass() {
  echo "PASS: $1"
}

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

echo "== 1. Check Kubernetes context =="

CONTEXT="$(kubectl config current-context)"
echo "Current context: ${CONTEXT}"

[[ "${CONTEXT}" == "docker-desktop" ]] || fail "Unexpected Kubernetes context"
pass "Kubernetes context"

echo
echo "== 2. Check AppProject =="

kubectl get appproject "${PROJECT}" -n "${ARGOCD_NAMESPACE}" >/dev/null \
  || fail "AppProject does not exist"

REPO="$(kubectl get appproject "${PROJECT}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.spec.sourceRepos[0]}')"

[[ "${REPO}" == "${EXPECTED_REPO}" ]] \
  || fail "Unexpected source repository: ${REPO}"

pass "Source repository allowlist"

DEST_SERVER="$(kubectl get appproject "${PROJECT}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.spec.destinations[0].server}')"

DEST_NAMESPACE="$(kubectl get appproject "${PROJECT}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.spec.destinations[0].namespace}')"

[[ "${DEST_SERVER}" == "${EXPECTED_SERVER}" ]] \
  || fail "Unexpected destination server: ${DEST_SERVER}"

[[ "${DEST_NAMESPACE}" == "${APP_NAMESPACE}" ]] \
  || fail "Unexpected destination namespace: ${DEST_NAMESPACE}"

pass "Destination allowlist"

CLUSTER_WHITELIST="$(kubectl get appproject "${PROJECT}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.spec.clusterResourceWhitelist}')"

[[ -z "${CLUSTER_WHITELIST}" || "${CLUSTER_WHITELIST}" == "[]" ]] \
  || fail "Cluster resource whitelist must be empty"

pass "Cluster resource whitelist is empty"

echo
echo "== 3. Check Application =="

APP_PROJECT="$(kubectl get application "${APPLICATION}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.spec.project}')"

[[ "${APP_PROJECT}" == "${PROJECT}" ]] \
  || fail "Application is using project: ${APP_PROJECT}"

APP_REPO="$(kubectl get application "${APPLICATION}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.spec.source.repoURL}')"

[[ "${APP_REPO}" == "${EXPECTED_REPO}" ]] \
  || fail "Application source repository mismatch"

APP_DEST="$(kubectl get application "${APPLICATION}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.spec.destination.namespace}')"

[[ "${APP_DEST}" == "${APP_NAMESPACE}" ]] \
  || fail "Application destination namespace mismatch"

pass "Application project and destination"

echo
echo "== 4. Check Argo CD application health =="

SYNC_STATUS="$(kubectl get application "${APPLICATION}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.status.sync.status}')"

HEALTH_STATUS="$(kubectl get application "${APPLICATION}" -n "${ARGOCD_NAMESPACE}" \
  -o jsonpath='{.status.health.status}')"

echo "Sync: ${SYNC_STATUS}"
echo "Health: ${HEALTH_STATUS}"

[[ "${SYNC_STATUS}" == "Synced" ]] || fail "Application is not Synced"
[[ "${HEALTH_STATUS}" == "Healthy" ]] || fail "Application is not Healthy"

pass "Application Synced and Healthy"

echo
echo "== 5. Check business resources =="

DEPLOYMENT_READY="$(kubectl get deployment "${APPLICATION}" -n "${APP_NAMESPACE}" \
  -o jsonpath='{.status.readyReplicas}')"

DEPLOYMENT_DESIRED="$(kubectl get deployment "${APPLICATION}" -n "${APP_NAMESPACE}" \
  -o jsonpath='{.spec.replicas}')"

echo "Deployment ready: ${DEPLOYMENT_READY:-0}/${DEPLOYMENT_DESIRED}"

[[ "${DEPLOYMENT_READY:-0}" == "${DEPLOYMENT_DESIRED}" ]] \
  || fail "Deployment replicas are not ready"

REDIS_READY="$(kubectl get statefulset redis -n "${APP_NAMESPACE}" \
  -o jsonpath='{.status.readyReplicas}')"

REDIS_DESIRED="$(kubectl get statefulset redis -n "${APP_NAMESPACE}" \
  -o jsonpath='{.spec.replicas}')"

echo "Redis ready: ${REDIS_READY:-0}/${REDIS_DESIRED}"

[[ "${REDIS_READY:-0}" == "${REDIS_DESIRED}" ]] \
  || fail "Redis StatefulSet is not ready"

PVC_STATUS="$(kubectl get pvc redis-data-redis-0 -n "${APP_NAMESPACE}" \
  -o jsonpath='{.status.phase}')"

echo "Redis PVC: ${PVC_STATUS}"

[[ "${PVC_STATUS}" == "Bound" ]] || fail "Redis PVC is not Bound"

kubectl get hpa "${APPLICATION}" -n "${APP_NAMESPACE}" >/dev/null \
  || fail "HPA does not exist"

pass "Deployment, Redis, PVC and HPA"

echo
echo "======================================"
echo "All AppProject validation checks passed"
echo "======================================"
