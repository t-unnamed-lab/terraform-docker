# =============================================================================
# VM INFRASTRUCTURE MODULE - OUTPUTS
# =============================================================================

output "user_infrastructure" {
  description = "Complete infrastructure details per user"
  value = {
    for user_name, user_config in var.users :
    user_name => {
      network = {
        subnet_cidr = user_config.subnet_cidr
        gateway     = user_config.gateway
      }
      
      external_access = {
        ssh_gateway = {
          hostname = "${user_name}-ssh-gateway"
          ip       = cidrhost(user_config.subnet_cidr, 5)
          ssh_port = user_config.external_access.ssh_gateway.ssh_port
          purpose  = "SSH Bastion/Gateway - único ponto de entrada SSH"
        }
        
        vpn_server = {
          hostname = "${user_name}-vpn-server"
          ip       = cidrhost(user_config.subnet_cidr, 6)
          ssh_port = user_config.external_access.vpn_server.ssh_port
          vpn_port = user_config.external_access.vpn_server.vpn_port
          purpose  = "VPN WireGuard - único ponto de entrada VPN"
        }
      }
      
      internal_vms = {
        for vm_name, vm_config in user_config.internal_vms :
        vm_name => {
          hostname = "${user_name}-${vm_name}"
          ip       = vm_name == "control" ? cidrhost(user_config.subnet_cidr, 10) : cidrhost(user_config.subnet_cidr, 20 + index([for k in keys(user_config.internal_vms) : k if k != "control"], vm_name))
          ssh_port = vm_config.ssh_port
          purpose  = vm_name == "control" ? "VM de Controle - gerencia outras VMs" : "VM Worker - workloads isolados"
        }
      }
    }
  }
}

output "security_summary" {
  description = "Security access matrix and isolation details"
  value = {
    isolation_level        = "Cada usuário tem rede isolada"
    external_access_points = "Apenas SSH Gateway e VPN Server por usuário"
    
    access_matrix = {
      for user_name, user_config in var.users :
      user_name => {
        isolation = "Usuário ${user_name} isolado de outros usuários"
        
        internet_to_user = [
          "SSH via ${user_name}-ssh-gateway:${user_config.external_access.ssh_gateway.ssh_port}",
          "VPN via ${user_name}-vpn-server:${user_config.external_access.vpn_server.vpn_port}",
        ]
        
        user_internal_access = [
          "SSH Gateway pode acessar todas VMs internas",
          "VPN permite acesso completo à subnet ${user_config.subnet_cidr}",
          "VMs internas NÃO têm acesso direto à internet",
        ]
      }
    }
  }
}

output "ansible_inventory" {
  description = "Ansible inventory in JSON format for automation"
  value = {
    all = {
      hosts = flatten([
        for user_name, user_config in var.users : [
          "${user_name}-ssh-gateway",
          "${user_name}-vpn-server",
          [for vm_name, vm_config in user_config.internal_vms : "${user_name}-${vm_name}"]
        ]
      ])
    }
    
    # Group by user
    user_groups = {
      for user_name, user_config in var.users :
      user_name => {
        hosts = flatten([
          "${user_name}-ssh-gateway",
          "${user_name}-vpn-server",
          [for vm_name, vm_config in user_config.internal_vms : "${user_name}-${vm_name}"]
        ])
      }
    }
    
    # Group by function
    external_access = {
      hosts = flatten([
        for user_name, user_config in var.users : [
          "${user_name}-ssh-gateway",
          "${user_name}-vpn-server"
        ]
      ])
    }
    
    internal_vms = {
      hosts = flatten([
        for user_name, user_config in var.users : [
          for vm_name, vm_config in user_config.internal_vms : "${user_name}-${vm_name}"
        ]
      ])
    }
    
    ssh_gateways = {
      hosts = [for user_name, user_config in var.users : "${user_name}-ssh-gateway"]
    }
    
    vpn_servers = {
      hosts = [for user_name, user_config in var.users : "${user_name}-vpn-server"]
    }
    
    control_vms = {
      hosts = [for user_name, user_config in var.users : "${user_name}-control" if contains(keys(user_config.internal_vms), "control")]
    }
    
    # Host variables
    _meta = {
      hostvars = merge(
        # External access VMs
        {
          for user_name, user_config in var.users :
          "${user_name}-ssh-gateway" => {
            ansible_host        = cidrhost(user_config.subnet_cidr, 5)
            ansible_port        = user_config.external_access.ssh_gateway.ssh_port
            ansible_user        = "ansible"
            ansible_password    = var.default_ansible_password
            user_group          = user_name
            vm_type             = "external"
            service_type        = "ssh-gateway"
            has_external_access = true
            subnet_cidr         = user_config.subnet_cidr
            gateway             = user_config.gateway
            cpus                = user_config.external_access.ssh_gateway.cpus
            memory              = user_config.external_access.ssh_gateway.memory
          }
        },
        {
          for user_name, user_config in var.users :
          "${user_name}-vpn-server" => {
            ansible_host        = cidrhost(user_config.subnet_cidr, 6)
            ansible_port        = user_config.external_access.vpn_server.ssh_port
            ansible_user        = "ansible"
            ansible_password    = var.default_ansible_password
            user_group          = user_name
            vm_type             = "external"
            service_type        = "vpn-server"
            has_external_access = true
            subnet_cidr         = user_config.subnet_cidr
            gateway             = user_config.gateway
            cpus                = user_config.external_access.vpn_server.cpus
            memory              = user_config.external_access.vpn_server.memory
            vpn_port            = user_config.external_access.vpn_server.vpn_port
          }
        },
        # Internal VMs
        merge([
          for user_name, user_config in var.users : {
            for vm_name, vm_config in user_config.internal_vms :
            "${user_name}-${vm_name}" => {
              ansible_host        = vm_name == "control" ? cidrhost(user_config.subnet_cidr, 10) : cidrhost(user_config.subnet_cidr, 20 + index([for k in keys(user_config.internal_vms) : k if k != "control"], vm_name))
              ansible_port        = vm_config.ssh_port
              ansible_user        = "ansible"
              ansible_password    = var.default_ansible_password
              user_group          = user_name
              vm_type             = "internal"
              service_type        = vm_name == "control" ? "control" : "worker"
              has_external_access = false
              subnet_cidr         = user_config.subnet_cidr
              gateway             = user_config.gateway
              cpus                = vm_config.cpus
              memory              = vm_config.memory
            }
          }
        ]...)
      )
    }
  }
}

output "container_names" {
  description = "List of all container names for easy management"
  value = flatten([
    for user_name, user_config in var.users : [
      "${var.environment}-${user_name}-ssh-gateway",
      "${var.environment}-${user_name}-vpn-server",
      [for vm_name, vm_config in user_config.internal_vms : "${var.environment}-${user_name}-${vm_name}"]
    ]
  ])
}

output "network_names" {
  description = "List of Docker networks created"
  value = [for user_name, user_config in var.users : "${var.environment}-${user_name}-network"]
}

output "volume_names" {
  description = "List of Docker volumes created"
  value = ["${var.environment}-ansible-ssh-keys"]
}