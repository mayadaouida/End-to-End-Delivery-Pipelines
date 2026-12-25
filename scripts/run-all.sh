#!/usr/bin/env bash
# Run in the VM. The whole set-up in one command; safe to run again.
# It asks for the tokens first, then needs nobody.
set -euo pipefail
cd "$(dirname "$0")/.."
PROFILE="${PROFILE:-cicd}"
export PROFILE

busy="$(docker ps --filter label=name.minikube.sigs.k8s.io --format '{{.Names}}' | grep -vx "$PROFILE" || true)"
if [ -n "$busy" ]; then
  echo "Another Minikube cluster is running: $busy" >&2
  echo "The memory is not enough for two. Stop it first: minikube stop -p NAME" >&2
  exit 1
fi

bash scripts/setup-jenkins.sh
bash scripts/first-build.sh        # before the cluster, while memory is free
bash scripts/create-cluster.sh
bash scripts/deploy.sh
