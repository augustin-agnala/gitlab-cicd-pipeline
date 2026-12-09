variable "target_host" {
  description = "Adresse ou nom DNS de la VM cible (ex. 10.56.0.20 pour la VM Vagrant de local/)"
  type        = string
}

variable "ssh_user" {
  description = "Compte SSH de déploiement sur la VM (membre du groupe docker)"
  type        = string
  default     = "deploy"
}

variable "image" {
  description = "Image à déployer, avec son tag (registre GitLab)"
  type        = string
}

variable "app_version" {
  description = "Version affichée par l'API (tag de l'image)"
  type        = string
  default     = "dev"
}

variable "registry_address" {
  description = "Registre d'images (ex. registry.lab.example:5050)"
  type        = string
}

variable "registry_user" {
  description = "Compte de lecture du registre"
  type        = string
}

variable "registry_pass" {
  description = "Mot de passe ou jeton de lecture du registre (variable CI masquée)"
  type        = string
  sensitive   = true
}

variable "published_port" {
  description = "Port HTTP exposé sur la VM"
  type        = number
  default     = 80
}
