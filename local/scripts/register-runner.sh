#!/usr/bin/env bash
# Enregistre le runner Docker auprès du GitLab local.
# Créer d'abord le runner dans l'interface (Admin > CI/CD > Runners > New instance runner,
# tag "docker"), puis passer le jeton d'authentification affiché :
#   RUNNER_AUTH_TOKEN=<a-remplir> ./scripts/register-runner.sh
set -euo pipefail
cd "$(dirname "$0")/.."

: "${RUNNER_AUTH_TOKEN:?jeton d authentification du runner attendu}"
GITLAB_URL="${GITLAB_URL:-http://gitlab.lab.example:8929}"

docker compose exec -T gitlab-runner gitlab-runner register \
  --non-interactive \
  --url "${GITLAB_URL}" \
  --token "${RUNNER_AUTH_TOKEN}" \
  --name lab-docker \
  --executor docker \
  --docker-image alpine:3.20 \
  --docker-privileged \
  --docker-volumes /certs/client \
  --docker-volumes /cache \
  --docker-extra-hosts "gitlab.lab.example:host-gateway" \
  --docker-extra-hosts "sonarqube.lab.example:host-gateway"

echo "Runner enregistré. Vérifier : docker compose exec gitlab-runner gitlab-runner verify"
