#!/usr/bin/env bash
# Usage: needs-build.sh [LAST_GOOD_COMMIT]
# Succeeds when something that affects the image changed since that commit.
# The deployment commit made by the pipeline touches only gitops/, so it does
# not start another build. Without this check the pipeline would loop forever.
set -euo pipefail
last="${1:-}"
if [ -z "$last" ] || ! git cat-file -e "$last^{commit}" 2>/dev/null; then
  echo "No earlier successful build to compare with: building"
  exit 0
fi
changed="$(git diff --name-only "$last" HEAD -- app ci Jenkinsfile)"
if [ -n "$changed" ]; then
  printf 'Changed since %s:\n%s\n' "$last" "$changed"
else
  echo "Nothing in app/, ci/ or Jenkinsfile changed since $last: skipping"
  exit 1
fi
