terraform {
  required_version = ">= 1.6"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }

  # État stocké dans GitLab (Terraform state HTTP du projet).
  # L'adresse et les identifiants sont passés par -backend-config dans .gitlab-ci.yml.
  backend "http" {}
}
