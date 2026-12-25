#!/usr/bin/env bash
# Run in the VM. Changes the cluster by hand and shows ArgoCD undoing it.
set -euo pipefail
kubectl config use-context "${PROFILE:-cicd}" >/dev/null
before="$(kubectl -n vprofile get deployment tomcat -o jsonpath='{.metadata.generation}')"
kubectl -n vprofile scale deployment tomcat --replicas=0
echo "Git says 1 replica. Waiting for ArgoCD..."
for i in $(seq 60); do
  sleep 2
  read -r now replicas <<< "$(kubectl -n vprofile get deployment tomcat -o jsonpath='{.metadata.generation} {.spec.replicas}')"
  if [ "$now" -ge $((before + 2)) ] && [ "$replicas" = 1 ]; then
    kubectl -n vprofile rollout status deployment/tomcat --timeout=10m
    echo "SELF-HEALED: back to 1 replica after about $((i * 2)) seconds"
    exit 0
  fi
done
echo "ArgoCD did not put it back within 2 minutes" >&2; exit 1
