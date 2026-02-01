# =============================================================================
# OUTPUTS DO AMBIENTE DE DESENVOLVIMENTO
# =============================================================================

# Infrastructure outputs
output "ssh_access" {
  description = "Comandos SSH para acesso às VMs"
  value       = module.vm_infrastructure.ssh_access
}

output "vm_ips" {
  description = "IPs internos das VMs"
  value       = module.vm_infrastructure.vm_ips
}

output "ansible_inventory" {
  description = "Inventário Ansible em formato JSON"
  value       = module.vm_infrastructure.ansible_inventory
}

# Layer outputs (when enabled)
output "layers_enabled" {
  description = "Status das camadas"
  value       = module.vm_infrastructure.layers_enabled
}

output "shared_layer" {
  description = "Detalhes da camada compartilhada"
  value       = module.vm_infrastructure.shared_layer
}

output "user_layers" {
  description = "Detalhes das camadas de usuário"
  value       = module.vm_infrastructure.user_layers
}

output "layer_commands" {
  description = "Comandos úteis para gerenciar camadas"
  value       = module.vm_infrastructure.layer_commands
}