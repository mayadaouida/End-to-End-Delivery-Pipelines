#!/usr/bin/env bash
# Run in the VM. Starts the first Jenkins build and waits for its image to
# reach gitops/. That first build also registers the webhook trigger.
set -euo pipefail
cd "$(dirname "$0")/.."
JENKINS="${JENKINS:-http://localhost:8090}"
JENKINS_ENV_FILE="${JENKINS_ENV_FILE:-$HOME/.delivery/jenkins.env}"
password="$(grep '^JENKINS_ADMIN_PASSWORD=' "$JENKINS_ENV_FILE" | cut -d= -f2-)"
jar="$(mktemp)"; trap 'rm -f "$jar"' EXIT
jenkins() { printf 'user = "admin:%s"\n' "$password" | curl -sS -K - -b "$jar" -c "$jar" "$@"; }
released() { git fetch --quiet origin main; ! git show origin/main:gitops/vprofile/kustomization.yaml | grep -q 'newTag: not-built-yet'; }

if released; then echo "BUILD DONE (an image was already released)"; exit 0; fi
crumb="$(jenkins -f "$JENKINS/crumbIssuer/api/json" | sed -E 's/.*"crumb":"([^"]+)".*/\1/')"
code="$(jenkins -o /dev/null -w '%{http_code}' -X POST -H "Jenkins-Crumb: $crumb" "$JENKINS/job/vprofile-delivery/build")"
[ "$code" = 201 ] || { echo "Jenkins did not accept the build (HTTP $code)" >&2; exit 1; }
echo "Build started. The first one downloads a lot and can take 15 minutes or more."
for _ in $(seq 120); do
  sleep 15
  if released; then echo "BUILD DONE"; exit 0; fi
  if jenkins "$JENKINS/job/vprofile-delivery/lastBuild/api/json" | grep -qE '"result":"(FAILURE|ABORTED|UNSTABLE)"'; then
    echo "The build failed. Last lines:" >&2
    jenkins "$JENKINS/job/vprofile-delivery/lastBuild/consoleText" | tail -40 >&2
    exit 1
  fi
done
echo "No release after 30 minutes" >&2; exit 1
