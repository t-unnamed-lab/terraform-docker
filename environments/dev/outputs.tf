# =============================================================================
# DEVELOPMENT ENVIRONMENT - OUTPUTS
# =============================================================================

output "user_infrastructure" {
  description = "Complete infrastructure details per user"
  value       = module.vm_infrastructure.user_infrastructure
}

output "security_summary" {
  description = "Security access matrix and isolation details"
  value       = module.vm_infrastructure.security_summary
}

output "ansible_inventory" {
  description = "Ansible inventory in JSON format for automation"
  value       = module.vm_infrastructure.ansible_inventory
  sensitive   = true
}

output "container_names" {
  description = "List of all container names for easy management"
  value       = module.vm_infrastructure.container_names
}

output "network_names" {
  description = "List of Docker networks created"
  value       = module.vm_infrastructure.network_names
}

output "volume_names" {
  description = "List of Docker volumes created"
  value       = module.vm_infrastructure.volume_names
}

# Quick access outputs for common operations
output "ssh_commands" {
  description = "SSH commands to access VMs with external access"
  value = {
    for user_name, user_config in var.users :
    user_name => merge(
      # Control VM (se existir)
      user_config.external_access.control != null ? {
        control = "ssh -p ${user_config.external_access.control.ssh_port} ansible@localhost"
      } : {},
      
      # VPN Server
      {
        vpn_server = "ssh -p ${user_config.external_access.vpn_server.ssh_port} ansible@localhost"
      },
      
      # Nota sobre VMs internas
      {
        internal_note = "VMs internas (firewall, vm1, vm2) não têm acesso SSH direto - use Control VM ou VPN para acessar"
      }
    )
  }
}

output "management_commands" {
  description = "Useful Docker management commands"
  value = {
    list_containers = "docker ps --filter 'name=dev-' --format 'table {{.Names}}\\t{{.Status}}\\t{{.Ports}}'"
    logs           = "docker logs dev-<user>-<vm>  # Example: docker logs dev-rafael-ssh-gateway"
    shell          = "docker exec -it dev-<user>-<vm> /bin/bash"
    stop_all       = "docker stop $(docker ps -q --filter 'name=dev-')"
    remove_all     = "docker rm $(docker ps -aq --filter 'name=dev-')"
  }
}