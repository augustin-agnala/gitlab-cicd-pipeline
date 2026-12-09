output "url" {
  description = "Adresse de l'API déployée"
  value       = "http://${var.target_host}${var.published_port == 80 ? "" : ":${var.published_port}"}/"
}

output "image" {
  description = "Image en service"
  value       = var.image
}

output "container_id" {
  value = docker_container.app.id
}
