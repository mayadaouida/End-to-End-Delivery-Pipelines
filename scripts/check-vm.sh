#!/usr/bin/env bash
# Run in the VM before create-cluster.sh. Read-only: changes nothing.
echo "CPU: $(nproc)   Disk free: $(df -h --output=avail / | tail -1 | tr -d ' ')"
free -h | head -3
for c in docker minikube kubectl git openssl curl; do command -v "$c" >/dev/null && echo "ok       $c" || echo "MISSING  $c"; done
docker compose version 2>/dev/null || echo "MISSING  docker compose plugin"
docker buildx version 2>/dev/null || echo "MISSING  docker buildx plugin"
docker info >/dev/null 2>&1 || echo "PROBLEM  this user cannot use Docker"
minikube version --short 2>/dev/null
echo "Minikube profiles (stop the running ones first: minikube stop -p NAME):"
minikube profile list 2>/dev/null
echo "Ports in use, out of 8090, 30080 and 30443:"
ss -ltn | grep -E ':(8090|30080|30443)\b' || echo none
