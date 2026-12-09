#!/usr/bin/env bash
# Crée la paire de clés du compte "deploy" (ed25519, sans phrase de passe, usage CI).
#  - .keys/deploy.pub est posée sur la VM par Vagrant/Ansible ;
#  - .keys/deploy est à coller dans la variable CI DEPLOY_SSH_KEY (type File).
# Le dossier .keys/ est ignoré par git.
set -euo pipefail
cd "$(dirname "$0")/.."
install -d -m 700 .keys
if [[ -f .keys/deploy ]]; then
  echo "Clé déjà présente : .keys/deploy"
else
  ssh-keygen -t ed25519 -N "" -C "notes-api-deploy" -f .keys/deploy
fi
echo
echo "Empreinte à mettre dans DEPLOY_KNOWN_HOSTS une fois la VM démarrée :"
echo "  ssh-keyscan -t ed25519 \${DEPLOY_IP:-10.56.0.20}"
