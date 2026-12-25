#!/usr/bin/env bash
# Run in the VM. Gives ArgoCD the application and waits until it is running.
set -euo pipefail
cd "$(dirname "$0")/.."
kubectl config use-context "${PROFILE:-cicd}" >/dev/null
kubectl apply -f argocd/application.yaml
echo "Waiting for ArgoCD to deploy (the first time it downloads four images)..."
state=""
for _ in $(seq 120); do
  now="$(kubectl -n argocd get application vprofile -o jsonpath='{.status.sync.status} {.status.health.status}')"
  if [ "$now" != "$state" ]; then echo "  $now"; state="$now"; fi
  [ "$state" = "Synced Healthy" ] && break
  sleep 10
done
bash scripts/validate.sh
