#!/usr/bin/env bash
# Run in the VM. Read-only check that what is in Git is what is running.
set -uo pipefail
cd "$(dirname "$0")/.."
URL="${URL:-http://localhost:30080}"
fail=0
check() { if [ "$2" = "$3" ]; then echo "PASS  $1: $2"; else echo "FAIL  $1: got '$2', expected '$3'"; fail=1; fi; }
app() { kubectl -n argocd get application vprofile -o jsonpath="$1" 2>/dev/null; }

git fetch --quiet origin main || { echo "FAIL  cannot read the repository"; exit 1; }
want="$(git show origin/main:gitops/vprofile/kustomization.yaml | awk '/newName:/{n=$2} /newTag:/{t=$2} END{print n":"t}')"
check "ArgoCD sync"      "$(app '{.status.sync.status}')" Synced
check "ArgoCD health"    "$(app '{.status.health.status}')" Healthy
check "ArgoCD revision"  "$(app '{.status.sync.revision}' | cut -c1-7)" "$(git rev-parse origin/main | cut -c1-7)"
check "Running image"    "$(kubectl -n vprofile get deploy tomcat -o jsonpath='{.spec.template.spec.containers[0].image}')" "$want"
check "Version answered" "$(curl -fsS -m 10 "$URL/version")" "${want##*:}"
for w in deployment/tomcat deployment/memcached deployment/rabbitmq statefulset/mariadb; do
  check "$w ready" "$(kubectl -n vprofile get "$w" -o jsonpath='{.status.readyReplicas}')" 1
done
# A real login goes through the database
jar="$(mktemp)"; trap 'rm -f "$jar"' EXIT
curl -fsS -m 20 -c "$jar" -o /dev/null "$URL/login"
to="$(curl -sS -m 20 -b "$jar" -c "$jar" -o /dev/null -w '%{redirect_url}' --data-urlencode username=admin_vp --data-urlencode password=admin_vp "$URL/login")"
check "Login" "${to##*/}" welcome
[ "$fail" = 0 ] && echo "All checks passed" || echo "Some checks failed"
exit "$fail"
