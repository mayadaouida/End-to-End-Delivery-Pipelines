#!/usr/bin/env bash
# Creates the application passwords directly in the cluster, with random
# values. They never go to Git. Safe to run again: existing ones are kept.
set -euo pipefail
cd "$(dirname "$0")/.."
pw() { openssl rand -hex 16; }
have() { kubectl get secret "$1" -n vprofile >/dev/null 2>&1; }

kubectl apply -f gitops/vprofile/namespace.yaml
if have mariadb-secret; then echo "mariadb-secret already exists, kept"; else
  kubectl create secret generic mariadb-secret -n vprofile \
    --from-literal=username=vprofile \
    --from-literal=password="$(pw)" \
    --from-literal=root-password="$(pw)"
fi
if have rabbitmq-secret; then echo "rabbitmq-secret already exists, kept"; else
  kubectl create secret generic rabbitmq-secret -n vprofile \
    --from-literal=username=vprofile \
    --from-literal=password="$(pw)"
fi
