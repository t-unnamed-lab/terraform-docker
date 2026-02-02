# =============================================================================
# TRAEFIK MODULE OUTPUTS
# =============================================================================

output "container_id" {
  description = "Traefik container ID"
  value       = docker_container.traefik.id
}

output "container_name" {
  description = "Traefik container name"
  value       = docker_container.traefik.name
}

output "network_name" {
  description = "Traefik network name"
  value       = var.network_name != "" ? var.network_name : docker_network.traefik[0].name
}

output "network_id" {
  description = "Traefik network ID (if created)"
  value       = var.network_name != "" ? null : docker_network.traefik[0].id
}

output "traefik_ip" {
  description = "Traefik container IP address"
  value       = var.traefik_ip != "" ? var.traefik_ip : cidrhost(var.traefik_subnet, 2)
}

output "http_url" {
  description = "HTTP URL for accessing services"
  value       = "http://${var.bind_ip == "0.0.0.0" ? "localhost" : var.bind_ip}:${var.http_port}"
}

output "https_url" {
  description = "HTTPS URL for accessing services (if enabled)"
  value       = var.enable_https ? "https://${var.bind_ip == "0.0.0.0" ? "localhost" : var.bind_ip}:${var.https_port}" : null
}

output "dashboard_url" {
  description = "Dashboard URL (if enabled)"
  value       = var.dashboard_enabled ? "http://${var.bind_ip == "0.0.0.0" ? "localhost" : var.bind_ip}:${var.dashboard_port}" : null
}

output "config_dir" {
  description = "Directory containing Traefik configuration"
  value       = var.config_dir
}

output "dynamic_config_dir" {
  description = "Directory for dynamic configuration files"
  value       = "${var.config_dir}/dynamic"
}
