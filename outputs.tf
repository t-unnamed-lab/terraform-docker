output "ansible_inventory" {
  value = {
    all = {
      hosts = keys(local.all_vms)
    }
    
    # Groups by VM type
    external_access = {
      hosts = [for vm_name, vm_config in local.all_vms : vm_name if vm_config.vm_type == "external"]
    }
    
    internal_vms = {
      hosts = [for vm_name, vm_config in local.all_vms : vm_name if vm_config.vm_type == "internal"]
    }
    
    # Groups by service type
    ssh_gateways = {
      hosts = [for vm_name, vm_config in local.all_vms : vm_name if vm_config.service_type == "ssh-gateway"]
    }
    
    vpn_servers = {
      hosts = [for vm_name, vm_config in local.all_vms : vm_name if vm_config.service_type == "vpn-server"]
    }
    
    control_vms = {
      hosts = [for vm_name, vm_config in local.all_vms : vm_name if vm_config.service_type == "control"]
    }
    
    # Groups by user
    user_groups = {
      for user_name in keys(var.users) : user_name => {
        hosts = [for vm_name, vm_config in local.all_vms : vm_name if vm_config.user_name == user_name]
      }
    }
    
    _meta = {
      hostvars = {
        for vm_name, vm_config in local.all_vms :
        vm_name => merge(
          {
            ansible_host         = vm_config.ip_address
            ansible_port         = vm_config.ssh_port
            ansible_user         = "ansible"
            ansible_password     = "ansible"
            user_group           = vm_config.user_name
            vm_type              = vm_config.vm_type
            service_type         = vm_config.service_type
            subnet_cidr          = vm_config.subnet_cidr
            gateway              = vm_config.gateway
            cpus                 = vm_config.cpus
            memory               = vm_config.memory
            has_external_access  = vm_config.has_external_access
          },
          # Add VPN specific vars
          vm_config.service_type == "vpn-server" ? {
            vpn_port = lookup(vm_config, "vpn_port", 51820)
          } : {}
        )
      }
    }
  }
}

output "user_infrastructure" {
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
          ip       = local.all_vms["${user_name}-ssh-gateway"].ip_address
          ssh_port = user_config.external_access.ssh_gateway.ssh_port
          purpose  = "SSH Bastion/Gateway - único ponto de entrada SSH"
        }
        vpn_server = {
          hostname = "${user_name}-vpn-server"
          ip       = local.all_vms["${user_name}-vpn-server"].ip_address
          ssh_port = user_config.external_access.vpn_server.ssh_port
          vpn_port = user_config.external_access.vpn_server.vpn_port
          purpose  = "VPN WireGuard - único ponto de entrada VPN"
        }
      }
      
      internal_vms = {
        for vm_name, vm_config in user_config.internal_vms :
        vm_name => {
          hostname = "${user_name}-${vm_name}"
          ip       = local.all_vms["${user_name}-${vm_name}"].ip_address
          ssh_port = vm_config.ssh_port
          purpose  = vm_name == "control" ? "VM de Controle - gerencia outras VMs" : "VM Worker - workloads isolados"
        }
      }
    }
  }
}

output "security_summary" {
  value = {
    isolation_level = "Cada usuário tem rede isolada"
    external_access_points = "Apenas SSH Gateway e VPN Server por usuário"
    
    access_matrix = {
      for user_name in keys(var.users) :
      user_name => {
        internet_to_user = [
          "SSH via ${user_name}-ssh-gateway:${var.users[user_name].external_access.ssh_gateway.ssh_port}",
          "VPN via ${user_name}-vpn-server:${var.users[user_name].external_access.vpn_server.vpn_port}"
        ]
        
        user_internal_access = [
          "SSH Gateway pode acessar todas VMs internas",
          "VPN permite acesso completo à subnet ${var.users[user_name].subnet_cidr}",
          "VMs internas NÃO têm acesso direto à internet"
        ]
        
        isolation = "Usuário ${user_name} isolado de outros usuários"
      }
    }
  }
}
