#!/usr/bin/env bash
# Run in the VM. Starts a Minikube cluster for this project, installs ArgoCD
# and creates the application passwords. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.."
PROFILE="${PROFILE:-cicd}"
MEMORY="${MEMORY:-3500}"
K8S_VERSION="${K8S_VERSION:-v1.34.3}"   # supported by ArgoCD 3.6

args=(start -p "$PROFILE" --driver=docker --cpus=3 --memory="$MEMORY"
      --kubernetes-version="$K8S_VERSION"
      --ports=30080:30080 --ports=30443:30443)
minikube "${args[@]}"
kubectl config use-context "$PROFILE"

# Server-side: the ArgoCD definitions are too large for a normal apply
kubectl apply --server-side --force-conflicts -k argocd/install
bash scripts/create-secrets.sh
echo "Waiting for ArgoCD (the first time can take several minutes)..."
kubectl -n argocd rollout status deployment --timeout=15m
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=10m

echo
echo "ArgoCD: https://${VM_IP:-192.168.56.40}:30443   (accept the self-signed certificate)"
echo "User:   admin"
echo "Password, run this to see it:"
echo "  kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"
echo "CLUSTER READY"
