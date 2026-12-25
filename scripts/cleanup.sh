#!/usr/bin/env bash
# Run in the VM. Deletes this project's cluster, Jenkins and its history.
# GitHub, Docker Hub and the other Minikube profiles are not touched.
set -euo pipefail
cd "$(dirname "$0")/.."
PROFILE="${PROFILE:-cicd}"
read -rp "Delete Minikube profile '$PROFILE' and Jenkins? Type yes: " answer
[ "$answer" = yes ] || { echo "Nothing deleted"; exit 1; }
minikube delete -p "$PROFILE"
export JENKINS_ENV_FILE="${JENKINS_ENV_FILE:-$HOME/.delivery/jenkins.env}" SMEE_URL=unused DOCKER_GID=0
docker compose -f jenkins/compose.yaml down --volumes
echo "The tokens are still in $JENKINS_ENV_FILE. Delete that file and revoke them on GitHub and Docker Hub if you are finished."
