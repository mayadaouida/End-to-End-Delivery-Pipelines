#!/usr/bin/env bash
# Run in the VM. Asks for the tokens once, keeps them in a private file in your
# home folder (outside the repository), then builds and starts Jenkins.
# To change a token: delete the file and run this again.
set -euo pipefail
cd "$(dirname "$0")/.."
VM_IP="${VM_IP:-192.168.56.40}"
export JENKINS_ENV_FILE="${JENKINS_ENV_FILE:-$HOME/.delivery/jenkins.env}"

ask() { local v; while :; do read -rp "$1: " v; [ -n "$v" ] && break; done; printf '%s' "$v"; }
ask_hidden() { local v; while :; do read -rsp "$1 (hidden while you paste): " v; echo >&2; [ -n "$v" ] && break; done; printf '%s' "$v"; }

if [ ! -f "$JENKINS_ENV_FILE" ]; then
  repo="$(git remote get-url origin)"
  echo "Repository: $repo"
  gh_user="$(ask 'GitHub username')"
  gh_token="$(ask_hidden 'GitHub token')"
  hub_user="$(ask 'Docker Hub username')"
  hub_token="$(ask_hidden 'Docker Hub access token')"

  # Check both tokens now, so a typing mistake does not show up mid-build
  tmp="$(mktemp -d)"
  if ! printf '%s' "$hub_token" | DOCKER_CONFIG="$tmp" docker login --username "${hub_user,,}" --password-stdin docker.io >/dev/null 2>&1; then
    rm -rf "$tmp"; echo "Docker Hub refused this username and token. Nothing was saved; run the script again." >&2; exit 1
  fi
  rm -rf "$tmp"
  # A dry run: asks GitHub for write access and creates nothing
  if ! GIT_TERMINAL_PROMPT=0 T_USER="$gh_user" T_PASS="$gh_token" git -c credential.helper= \
      -c credential.helper='!f() { echo "username=$T_USER"; echo "password=$T_PASS"; }; f' \
      push --dry-run "$repo" HEAD:refs/heads/token-check >/dev/null 2>&1; then
    echo "GitHub refused this token for $repo. It needs Contents: read and write on this repository." >&2
    echo "Nothing was saved; run the script again." >&2; exit 1
  fi
  echo "Both tokens work."

  smee="$(curl -fsS -o /dev/null -w '%{redirect_url}' https://smee.io/new || true)"
  case "$smee" in https://smee.io/*) ;; *) smee="$(ask 'Open https://smee.io/new in a browser and paste its address')" ;; esac
  mkdir -p "$(dirname "$JENKINS_ENV_FILE")"
  chmod 700 "$(dirname "$JENKINS_ENV_FILE")"
  (umask 077; cat > "$JENKINS_ENV_FILE" <<EOF
REPO_URL=$repo
JENKINS_URL=http://$VM_IP:8090/
JENKINS_ADMIN_PASSWORD=$(openssl rand -hex 10)
WEBHOOK_SECRET=$(openssl rand -hex 20)
SMEE_URL=$smee
GITHUB_USER=$gh_user
GITHUB_TOKEN=$gh_token
DOCKERHUB_USER=${hub_user,,}
DOCKERHUB_PASSWORD=$hub_token
EOF
  )
fi

value() { grep "^$1=" "$JENKINS_ENV_FILE" | cut -d= -f2-; }
SMEE_URL="$(value SMEE_URL)"
DOCKER_GID="$(stat -c %g /var/run/docker.sock)"
export SMEE_URL DOCKER_GID
docker compose -f jenkins/compose.yaml up -d --build

printf 'Waiting for Jenkins'
for _ in $(seq 60); do
  if curl -fsS -o /dev/null http://localhost:8090/login 2>/dev/null; then ready=1; break; fi
  printf .; sleep 5
done
echo
[ "${ready:-}" = 1 ] || { echo "Jenkins did not start. See: docker logs delivery-jenkins-jenkins-1" >&2; exit 1; }

# Add the webhook with the same GitHub token, if it is allowed to. The token
# goes in through stdin, so it does not show in the process list.
repo_path="$(value REPO_URL | sed -E 's#^https://([^/@]*@)?github.com/##; s#\.git$##')"
api="${GITHUB_API:-https://api.github.com}/repos/$repo_path/hooks"
gh_api() { printf 'header = "Authorization: Bearer %s"\n' "$(value GITHUB_TOKEN)" | curl -sS -K - -H 'Accept: application/vnd.github+json' "$@"; }
hooks="$(gh_api "$api" || true)"
if grep -qF "$SMEE_URL" <<< "$hooks"; then
  hook=ready
else
  body="$(printf '{"name":"web","active":true,"events":["push"],"config":{"url":"%s","content_type":"json","secret":"%s"}}' "$SMEE_URL" "$(value WEBHOOK_SECRET)")"
  code="$(gh_api -o /dev/null -w '%{http_code}' -X POST --data @<(printf '%s' "$body") "$api" || true)"
  if [ "$code" = 201 ]; then hook=ready; else hook="missing (GitHub answered $code)"; fi
fi

echo "Jenkins:  http://$VM_IP:8090   user: admin"
echo "Password: grep ADMIN_PASSWORD $JENKINS_ENV_FILE"
echo "Webhook:  $hook"
if [ "$hook" != ready ]; then
  echo "  Add it in the repository, Settings > Webhooks, type application/json."
  echo "  Address and secret: grep -E 'SMEE_URL|WEBHOOK_SECRET' $JENKINS_ENV_FILE"
  echo "  Until then Jenkins still checks GitHub every 5 minutes."
fi
echo "JENKINS READY"
