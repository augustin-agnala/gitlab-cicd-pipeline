# Pipeline GitLab CI/CD : de la merge request au conteneur en service

Une API Flask et la chaîne complète qui l'entoure : lint, tests, analyse SonarQube, image Docker, scan Trivy, déploiement par Terraform sur une VM préparée par Ansible.

![CI](https://github.com/augustin-agnala/gitlab-cicd-pipeline/actions/workflows/ci.yml/badge.svg) ![GitLab CI](https://img.shields.io/badge/GitLab%20CI-6%20%C3%A9tapes-1f2937) ![Terraform](https://img.shields.io/badge/Terraform-provider%20Docker-1f2937) ![SonarQube](https://img.shields.io/badge/SonarQube-Trivy-1f2937) ![Python](https://img.shields.io/badge/Python-3.12-1f2937)

![Chaîne CI/CD](docs/diagrams/chaine-cicd.svg)

> **English summary.** A complete GitLab CI/CD chain around a minimal Flask API: ruff and hadolint linting, pytest with JUnit and coverage reports, a blocking SonarQube quality gate, Docker image pushed to the GitLab registry, a Trivy scan that blocks on fixable critical issues, then Terraform (Docker provider over SSH, state stored in GitLab) deploys the container on a Debian VM built with Vagrant and prepared with Ansible. A GitHub Actions workflow mirrors the CI part.

## Vue d'ensemble

Projet du cycle ingénieur ESEO (option Cloud, Systèmes et Sécurité, janvier 2026), réalisé à deux, puis reconstruit en dépôt unique. Objectif : une preuve de concept de livraison continue pour une application conteneurisée, où chaque modification est testée, auditée (qualité et sécurité), empaquetée, puis déployée sans intervention sur une machine cible décrite en code. Règles de branches : sur `feature/*`, construction, tests, audit et image taguée au commit ; sur `main`, en plus, image `latest` et déploiement.

## Points clés

- **Six étapes** (`lint`, `test`, `quality`, `build`, `scan`, `deploy`) avec rapports JUnit et couverture Cobertura remontés dans les merge requests.
- **Portes bloquantes** : porte qualité SonarQube attendue, vulnérabilité CRITICAL corrigeable bloquante ; le reste est rapporté sans bloquer.
- **Déploiement déclaratif** : Terraform pilote le conteneur sur la VM par le provider Docker via SSH, état stocké et verrouillé dans GitLab, un seul déploiement à la fois (`resource_group`).
- **Aucun identifiant dans le dépôt** : variables CI masquées, fichiers ignorés, jeton de job à durée de vie courte pour le registre ; le plan Terraform, qui contient les identifiants du registre, ne sort jamais en artefact.
- **Conteneur durci** : lecture seule, sans capacités, `no-new-privileges`, utilisateur non root, healthcheck.
- **Miroir GitHub Actions** de la partie CI qui n'a pas besoin de serveurs.

## Architecture

### Pipeline

La chaîne (schéma ci-dessus) tient dans [`.gitlab-ci.yml`](.gitlab-ci.yml) :

| Étape | Jobs | Ce qui fait échouer le pipeline |
|---|---|---|
| lint | `ruff`, `hadolint`, `terraform-validate` (si `infra/terraform` change) | style ou erreur Python, Dockerfile douteux, Terraform mal formé |
| test | `pytest` (rapport JUnit, couverture Cobertura affichée dans les merge requests) | un test rouge |
| quality | `sonarqube` (porte qualité attendue : `sonar.qualitygate.wait=true`) | porte qualité rouge |
| build | `build-image` (Docker-in-Docker avec TLS, cache depuis `latest`) | échec de construction |
| scan | `trivy` (rapport pour l'onglet Sécurité, tableau HIGH et CRITICAL dans le journal) | une vulnérabilité CRITICAL corrigeable |
| deploy | `release` (tag `latest`), `deploy-staging` (Terraform), `terraform-plan` sur les merge requests | plan ou apply en erreur |

### Déploiement

Le provider Docker de Terraform se connecte au démon de la VM par SSH (`ssh://deploy@vm`), tire l'image du commit et remplace le conteneur, sans copier le code source sur la cible. L'état est stocké dans GitLab (backend HTTP) et verrouillé pendant l'apply ; le job utilise un `resource_group`. Plan et apply sont dans le même job.

La VM cible est créée par Vagrant et préparée par Ansible à la création : Docker CE depuis le dépôt officiel, compte `deploy` dans le groupe `docker`, SSH sans mot de passe.

### Environnement local

![Environnement local](docs/diagrams/environnement-local.svg)

### Miroir GitHub

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) : ruff et hadolint, pytest sous Python 3.11 et 3.12, Trivy en mode `fs` (dépendances, bloquant sur HIGH et CRITICAL corrigeables) et `config` (Dockerfile, Terraform, compose, informatif), construction de l'image, démarrage du conteneur en lecture seule avec appel de `/health`, scan Trivy de l'image. SonarQube et le déploiement restent côté GitLab.

## Stack

| Domaine | Outils |
|---|---|
| Application | Python 3.12, Flask 3, gunicorn, pytest, pytest-cov, ruff |
| CI/CD | GitLab CI (stages, `needs`, `rules`, `resource_group`, environnements), GitHub Actions |
| Qualité et sécurité | SonarQube, Trivy (image, fs, config), hadolint |
| Conteneurs | Docker, Docker-in-Docker avec TLS, registre GitLab |
| Infrastructure en code | Terraform (providers `kreuzwerker/docker` et `local`, backend HTTP GitLab), Ansible, Vagrant, VirtualBox |
| Environnement local | Docker Compose : GitLab CE 17, GitLab Runner, SonarQube 10 Community, PostgreSQL 16 |

## Démarrage rapide

**Application et tests seuls** :

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install -r requirements-dev.txt
ruff check . && pytest --cov
gunicorn wsgi:app --bind 127.0.0.1:8000   # puis curl http://127.0.0.1:8000/health
```

**Chaîne complète** (environ 8 Go de RAM libres, Docker et VirtualBox sur l'hôte) :

```bash
cd local
cp .env.example .env                       # mot de passe PostgreSQL de SonarQube
# /etc/hosts : gitlab.lab.example et sonarqube.lab.example vers l'hôte
docker compose up -d                       # GitLab met plusieurs minutes à démarrer
RUNNER_AUTH_TOKEN=<a-remplir> ./scripts/register-runner.sh   # jeton créé dans l'admin GitLab, tag "docker"
./scripts/gen-deploy-key.sh && vagrant up  # VM cible 10.56.0.20, Docker installé par Ansible
```

Variables CI/CD (masquées) du projet GitLab :

| Variable | Contenu |
|---|---|
| `SONAR_HOST_URL` | `http://sonarqube.lab.example:9000` |
| `SONAR_TOKEN` | jeton d'analyse créé dans SonarQube, `<a-remplir>` |
| `DEPLOY_HOST`, `DEPLOY_USER` | `10.56.0.20`, `deploy` |
| `DEPLOY_SSH_KEY` | type File : contenu de `local/.keys/deploy` |
| `DEPLOY_KNOWN_HOSTS` | sortie de `ssh-keyscan -t ed25519 10.56.0.20` |

Points d'attention : le registre local est servi en HTTP et doit être déclaré en `insecure-registries` dans le démon Docker de la VM ; une plage hors de celle que VirtualBox accepte par défaut pour les réseaux host-only doit être autorisée dans `/etc/vbox/networks.conf`. Sans `SONAR_HOST_URL` ni `DEPLOY_HOST`, les jobs correspondants sont absents du pipeline.

## Structure du dépôt

```
.
├── app/                     API Flask (fabrique create_app, routes /, /health, /api/notes)
├── tests/                   tests pytest (11 tests)
├── wsgi.py                  point d'entrée gunicorn
├── Dockerfile               image python:3.12-slim, utilisateur non root, healthcheck
├── .gitlab-ci.yml           pipeline complet
├── .github/workflows/ci.yml miroir GitHub de la partie CI
├── sonar-project.properties
├── infra/
│   ├── terraform/           provider Docker via SSH, inventaire Ansible généré, backend GitLab
│   └── ansible/             préparation de la VM (Docker CE, compte deploy, SSH)
├── local/
│   ├── docker-compose.yml   GitLab CE + runner + SonarQube + PostgreSQL
│   ├── Vagrantfile          VM cible Debian 12
│   ├── runner/              exemple de config.toml du runner
│   └── scripts/             enregistrement du runner, clé de déploiement
└── docs/diagrams/           sources Graphviz et SVG générés
```

## État du projet

- Vérifié sur cette version : 11 tests, couverture de 96 % des lignes et branches de `app/` (mesure locale, Python 3.14), lint ruff propre, YAML validés par yamllint, playbook validé par `ansible-playbook --syntax-check`, Vagrantfile par `ruby -c`, compose par `docker compose config`.
- Non vérifié : `terraform validate` et le pipeline GitLab complet n'ont pas été rejoués sur la machine de préparation. Le déploiement Terraform est écrit et relu, pas éprouvé de bout en bout sous cette forme.
- Projet d'origine : les archives ne contiennent ni journaux de pipeline ni mesures (durées, nombre de vulnérabilités) ; aucun chiffre n'est donné sur la version de 2026.
- Dépôt reconstruit et nettoyé à partir des fichiers du projet d'origine : deux dépôts de janvier 2026 (`app-cicd` pour l'application et le pipeline, `infra-cicd` pour Terraform et Ansible avec son propre pipeline), guide de la preuve de concept, fichiers d'environnement. Le projet tournait sur le GitLab de l'école, avec un runner Docker en mode privilégié (Docker-in-Docker) et un serveur SonarQube fourni par l'école.
- Repris du projet : l'architecture (application conteneurisée, étapes du pipeline, règles par branche, Terraform et Ansible pour la cible, VM Vagrant Debian, GitLab et runner en conteneurs).
- Réécrit ou ajouté : l'API (étendue de deux routes à une petite API de notes, avec ses tests), le Dockerfile (non root, gunicorn, healthcheck), l'étape de lint, la porte qualité bloquante, le scan Trivy bloquant, le déploiement par le provider Docker de Terraform avec état dans GitLab, le playbook corrigé pour Debian, SonarQube dans le compose, le workflow GitHub.
- Écarts avec la version d'origine : SonarQube et Trivy y étaient en `allow_failure` avec `--exit-code 0` ; l'identifiant SonarQube figurait en clair dans `.gitlab-ci.yml` et `sonar-project.properties` ; Terraform ne faisait que générer l'inventaire Ansible et le conteneur était relancé par une suite de commandes `ssh ... docker run` ; le playbook installait le dépôt Docker d'Ubuntu « focal » sur une VM Debian ; le déploiement désactivait la vérification des clés SSH.
- Retirés : identifiants, adresses du réseau de l'école et du labo, noms de machines.

## Mon rôle

- Projet d'origine mené à deux du début à la fin, sans découpage écrit : pipeline de livraison (`build`, `test`, `audit`, `delivery`, `deploy`) avec ses règles par branche et ses rapports ; dépôt d'infrastructure (Terraform qui génère l'inventaire de la VM, playbook Ansible qui installe Docker, pipeline `provision` puis `configure`) ; déploiement par SSH depuis le registre ; environnement d'exécution (`docker-compose` pour GitLab CE et son runner, `Vagrantfile` de la VM cible).
- Reprise seul de l'ensemble pour ce dépôt unique, corrigé et complété (voir [État du projet](#état-du-projet)).

## Licence

Licence MIT (voir [LICENSE](LICENSE)). Les marques citées appartiennent à leurs propriétaires.
