# =============================================================================
# OUTPUTS - LAYERED INFRASTRUCTURE WITH DYNAMIC SEGMENTS
# =============================================================================

output "layers_enabled" {
  description = "Status das camadas"
  value       = var.enable_layers
}

output "shared_layer" {
  description = "Detalhes da camada compartilhada"
  value = var.enable_layers ? {
    group_prefix = var.shared_layer.group_prefix
    segments = {
      for segment_name, segment_config in var.shared_layer.segments : segment_name => {
        network = {
          name        = "${var.shared_layer.group_prefix}_${segment_name}"
          subnet_cidr = segment_config.subnet_cidr
        }
        vms = {
          for vm_name, vm_config in segment_config.vms : vm_name => {
            name     = "${var.environment}-${var.shared_layer.group_prefix}-${segment_name}-${vm_name}"
            hostname = "${var.shared_layer.group_prefix}-${segment_name}-${vm_name}"
            ip       = cidrhost(segment_config.subnet_cidr, 10 + index(keys(segment_config.vms), vm_name))
            purpose  = vm_config.purpose
          }
        }
      }
    }
  } : null
}

output "user_layers" {
  description = "Detalhes das camadas de usuário"
  value = var.enable_layers ? {
    for user_name, user_config in var.user_layers : user_name => {
      user_id      = user_config.user_id
      group_prefix = user_config.group_prefix
      segments = {
        for segment_name, segment_config in user_config.segments : segment_name => {
          network = {
            name        = "${user_config.group_prefix}_${segment_name}"
            subnet_cidr = segment_config.subnet_cidr
          }
          vms = {
            for vm_name, vm_config in segment_config.vms : vm_name => {
              name     = "${var.environment}-${user_config.group_prefix}-${segment_name}-${vm_name}"
              hostname = "${user_config.group_prefix}-${segment_name}-${vm_name}"
              ip       = cidrhost(segment_config.subnet_cidr, 10 + index(keys(segment_config.vms), vm_name))
              purpose  = vm_config.purpose
            }
          }
        }
      }
    }
  } : null
}

output "layer_commands" {
  description = "Comandos úteis para gerenciar camadas"
  value = var.enable_layers ? {
    list_networks          = "docker network ls --filter 'label=layer'"
    list_shared_containers = "docker ps --filter 'label=layer=shared' --format 'table {{.Names}}\\t{{.Status}}\\t{{.Networks}}'"
    list_user_containers   = "docker ps --filter 'label=layer=user' --format 'table {{.Names}}\\t{{.Status}}\\t{{.Networks}}'"
    shell_shared           = "docker exec -it ${var.environment}-${var.shared_layer.group_prefix}-<segment>-<vm> /bin/bash"
    shell_user             = "docker exec -it ${var.environment}-<group-prefix>-<segment>-<vm> /bin/bash"
    list_by_group          = "docker ps --filter 'label=group=<group-prefix>' --format 'table {{.Names}}\\t{{.Status}}\\t{{.Networks}}'"
    list_by_segment        = "docker ps --filter 'label=segment=<segment>' --format 'table {{.Names}}\\t{{.Status}}\\t{{.Networks}}'"
  } : null
}

# Traditional infrastructure outputs
output "ssh_access" {
  description = "Comandos SSH para acesso às VMs externas"
  value = {
    for user_name, user_config in var.users :
    user_name => {
      for vm_name, vm_config in user_config.external_access :
      vm_name => "ssh -p ${vm_config.ssh_port} ansible@localhost"
    }
  }
}

output "vm_ips" {
  description = "IPs internos das VMs por usuário"
  value = {
    for user_name, user_config in var.users :
    user_name => merge(
      {
        for vm_name, vm_config in user_config.external_access :
        vm_name => vm_name == "vpn_server" ? cidrhost(user_config.subnet_cidr, 6) : cidrhost(user_config.subnet_cidr, 10)
      },
      {
        for vm_name, vm_config in user_config.internal_vms :
        vm_name => vm_name == "firewall" ? cidrhost(user_config.subnet_cidr, 5) : cidrhost(user_config.subnet_cidr, 20 + index([for k, v in user_config.internal_vms : k if k != "firewall"], vm_name))
      }
    )
  }
}

output "ansible_inventory" {
  description = "Inventário Ansible em formato JSON"
  value = {
    all = {
      children = merge(
        # Traditional infrastructure
        {
          for user_name, user_config in var.users :
          "${user_name}_traditional" => {
            hosts = merge(
              {
                for vm_name, vm_config in user_config.external_access :
                "${user_name}-${vm_name}" => {
                  ansible_host = vm_name == "vpn_server" ? cidrhost(user_config.subnet_cidr, 6) : cidrhost(user_config.subnet_cidr, 10)
                  ansible_ssh_common_args = "-o ProxyCommand='ssh -p ${vm_config.ssh_port} -W %h:%p ansible@localhost'"
                  vm_type = "external"
                }
              },
              {
                for vm_name, vm_config in user_config.internal_vms :
                "${user_name}-${vm_name}" => {
                  ansible_host = vm_name == "firewall" ? cidrhost(user_config.subnet_cidr, 5) : cidrhost(user_config.subnet_cidr, 20 + index([for k, v in user_config.internal_vms : k if k != "firewall"], vm_name))
                  vm_type = "internal"
                }
              }
            )
          }
        },
        # Layered infrastructure
        var.enable_layers ? {
          shared_layer = {
            hosts = merge([
              for segment_name, segment_config in var.shared_layer.segments : {
                for vm_name, vm_config in segment_config.vms : "${var.shared_layer.group_prefix}-${segment_name}-${vm_name}" => {
                  ansible_host = cidrhost(segment_config.subnet_cidr, 10 + index(keys(segment_config.vms), vm_name))
                  layer = "shared"
                  segment = segment_name
                  group = var.shared_layer.group_prefix
                }
              }
            ]...)
          }
        } : {},
        var.enable_layers ? {
          for user_name, user_config in var.user_layers :
          "${user_name}_layer" => {
            hosts = merge([
              for segment_name, segment_config in user_config.segments : {
                for vm_name, vm_config in segment_config.vms : "${user_config.group_prefix}-${segment_name}-${vm_name}" => {
                  ansible_host = cidrhost(segment_config.subnet_cidr, 10 + index(keys(segment_config.vms), vm_name))
                  layer = "user"
                  segment = segment_name
                  user = user_name
                  group = user_config.group_prefix
                }
              }
            ]...)
          }
        } : {}
      )
    }
  }
}