#!/usr/bin/env bash
# Usage: update-manifest.sh IMAGE TAG
# Writes the new image into gitops/ and pushes that one change to main.
# Git gets its credentials from the CI server that calls this script.
set -euo pipefail
image="$1" tag="$2"
file=gitops/vprofile/kustomization.yaml
[[ "$image" =~ ^[a-z0-9./:_-]+$ && "$tag" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "Unexpected image or tag" >&2; exit 1; }

for attempt in 1 2 3 4 5; do
  # Always start from the newest main, in case someone pushed meanwhile
  git fetch --quiet origin +refs/heads/main:refs/remotes/origin/main
  git checkout --quiet --force -B gitops-update origin/main
  sed -i -E "s|^( *newName:).*|\1 $image|; s|^( *newTag:).*|\1 $tag|" "$file"
  grep -q "newName: $image\$" "$file" && grep -q "newTag: $tag\$" "$file"
  if git diff --quiet -- "$file"; then
    echo "$file already has $image:$tag"
    exit 0
  fi
  git -c user.name="${CI_NAME:-CI}" -c user.email="ci@users.noreply.github.com" \
    commit --quiet -m "deploy: $tag" -- "$file"
  if git push --quiet origin HEAD:refs/heads/main; then
    echo "Pushed: $image:$tag"
    exit 0
  fi
  echo "Push $attempt was refused, trying again"
  sleep $((attempt * 2))
done
exit 1
