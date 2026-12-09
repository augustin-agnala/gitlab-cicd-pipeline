# Déploiement de notes-api sur la VM cible.
#
# Le provider Docker pilote le démon de la VM à travers SSH : pas d'agent à
# installer, pas de port Docker exposé. La VM elle-même est créée par Vagrant
# (local/Vagrantfile) et préparée par Ansible (infra/ansible) ; Terraform gère
# ce qui tourne dessus et en garde l'état dans GitLab.

provider "docker" {
  host     = "ssh://${var.ssh_user}@${var.target_host}:22"
  ssh_opts = ["-o", "BatchMode=yes"]

  registry_auth {
    address  = var.registry_address
    username = var.registry_user
    password = var.registry_pass
  }
}

resource "docker_image" "app" {
  name          = var.image
  keep_locally  = true
  pull_triggers = [var.image]
}

resource "docker_network" "app" {
  name = "notes-api"
}

resource "docker_container" "app" {
  name    = "notes-api"
  image   = docker_image.app.image_id
  restart = "unless-stopped"

  env = [
    "APP_ENV=staging",
    "APP_VERSION=${var.app_version}",
  ]

  ports {
    internal = 8000
    external = var.published_port
  }

  networks_advanced {
    name = docker_network.app.name
  }

  healthcheck {
    test         = ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=2)"]
    interval     = "30s"
    timeout      = "3s"
    retries      = 3
    start_period = "10s"
  }

  read_only = true

  tmpfs = {
    "/tmp" = "rw,noexec,nosuid,size=16m"
  }
  capabilities {
    drop = ["ALL"]
  }
  security_opts = ["no-new-privileges"]

  log_driver = "json-file"

  log_opts = {
    max-size = "10m"
    max-file = "3"
  }
}

# Inventaire Ansible généré à partir des mêmes variables : une seule source
# de vérité pour l'adresse de la VM (c'était le rôle de Terraform dans le POC).
resource "local_file" "ansible_inventory" {
  filename        = "${path.module}/../ansible/inventory.ini"
  file_permission = "0644"

  content = templatefile("${path.module}/templates/inventory.ini.tftpl", {
    host     = var.target_host
    ssh_user = var.ssh_user
  })
}
