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
      
      external_access = merge(
        # Control VM (se existir)
        user_config.external_access.control != null ? {
          control = {
            hostname = "${user_name}-control"
            ip       = cidrhost(user_config.subnet_cidr, 10)
            ssh_port = user_config.external_access.control.ssh_port
            purpose  = "VM de Controle - único ponto de entrada SSH"
          }
        } : {},
        
        # VPN Server
        {
          vpn_server = {
            hostname = "${user_name}-vpn-server"
            ip       = cidrhost(user_config.subnet_cidr, 6)
            ssh_port = user_config.external_access.vpn_server.ssh_port
            vpn_port = user_config.external_access.vpn_server.vpn_port
            purpose  = "VPN WireGuard - único ponto de entrada VPN"
          }
        }
      )
      
      internal_vms = {
        for vm_name, vm_config in user_config.internal_vms :
        vm_name => {
          hostname = "${user_name}-${vm_name}"
          ip       = vm_name == "firewall" ? cidrhost(user_config.subnet_cidr, 5) : cidrhost(user_config.subnet_cidr, 20 + index([for k, v in user_config.internal_vms : k if k != "firewall"], vm_name))
          purpose  = vm_name == "firewall" ? "VM Firewall/NAT - controla comunicação entre redes" : "VM Worker - workloads isolados"
        }
      }
    }
  }
}

output "security_summary" {
  description = "Security access matrix and isolation details"
  value = {
    isolation_level        = "Cada usuário tem rede isolada"
    external_access_points = "Apenas Control VM e VPN Server por usuário"
    
    access_matrix = {
      for user_name, user_config in var.users :
      user_name => {
        isolation = "Usuário ${user_name} isolado de outros usuários"
        
        internet_to_user = compact([
          user_config.external_access.control != null ? "SSH via ${user_name}-control:${user_config.external_access.control.ssh_port}" : null,
          "VPN via ${user_name}-vpn-server:${user_config.external_access.vpn_server.vpn_port}",
        ])
        
        user_internal_access = compact([
          user_config.external_access.control != null ? "Control VM pode acessar todas VMs internas via SSH" : null,
          "VPN permite acesso completo à subnet ${user_config.subnet_cidr}",
          "VMs internas NÃO têm acesso direto à internet",
          "VM Firewall controla comunicação NAT entre redes",
        ])
      }
    }
  }
}

output "ansible_inventory" {
  description = "Ansible inventory in JSON format for automation"
  value = {
    all = {
      hosts = flatten([
        for user_name, user_config in var.users : concat(
          # Control VM (se existir)
          user_config.external_access.control != null ? ["${user_name}-control"] : [],
          # VPN Server
          ["${user_name}-vpn-server"],
          # Internal VMs
          [for vm_name, vm_config in user_config.internal_vms : "${user_name}-${vm_name}"]
        )
      ])
    }
    
    # Groups by VM type
    control_vms = {
      hosts = [for user_name, user_config in var.users : "${user_name}-control" if user_config.external_access.control != null]
    }
    
    vpn_servers = {
      hosts = [for user_name, user_config in var.users : "${user_name}-vpn-server"]
    }
    
    firewall_vms = {
      hosts = [for user_name, user_config in var.users : "${user_name}-firewall" if contains(keys(user_config.internal_vms), "firewall")]
    }
    
    worker_vms = {
      hosts = flatten([
        for user_name, user_config in var.users : [
          for vm_name, vm_config in user_config.internal_vms : "${user_name}-${vm_name}"
          if vm_name != "firewall"
        ]
      ])
    }
    
    # Host variables
    _meta = {
      hostvars = merge(
        # External access VMs - Control
        {
          for user_name, user_config in var.users :
          "${user_name}-control" => {
            ansible_host        = cidrhost(user_config.subnet_cidr, 10)
            ansible_port        = user_config.external_access.control.ssh_port
            ansible_user        = "ansible"
            ansible_password    = var.default_ansible_password
            user_group          = user_name
            vm_type             = "external"
            service_type        = "control"
            has_external_access = true
            subnet_cidr         = user_config.subnet_cidr
            gateway             = user_config.gateway
            cpus                = user_config.external_access.control.cpus
            memory              = user_config.external_access.control.memory
          }
          if user_config.external_access.control != null
        },
        # External access VMs - VPN Server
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
        # Internal VMs (sem SSH externo)
        merge([
          for user_name, user_config in var.users : {
            for vm_name, vm_config in user_config.internal_vms :
            "${user_name}-${vm_name}" => {
              ansible_host        = vm_name == "firewall" ? cidrhost(user_config.subnet_cidr, 5) : cidrhost(user_config.subnet_cidr, 20 + index([for k, v in user_config.internal_vms : k if k != "firewall"], vm_name))
              ansible_user        = "ansible"
              ansible_password    = var.default_ansible_password
              user_group          = user_name
              vm_type             = "internal"
              service_type        = vm_name == "firewall" ? "firewall" : "worker"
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
  sensitive = true
}

output "container_names" {
  description = "List of Docker containers created"
  value = flatten([
    for user_name, user_config in var.users : concat(
      user_config.external_access.control != null ? ["${var.environment}-${user_name}-control"] : [],
      ["${var.environment}-${user_name}-vpn-server"],
      [for vm_name, vm_config in user_config.internal_vms : "${var.environment}-${user_name}-${vm_name}"]
    )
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

output "management_commands" {
  description = "Useful Docker management commands"
  value = {
    list_containers = "docker ps --filter 'name=${var.environment}-' --format 'table {{.Names}}\\t{{.Status}}\\t{{.Ports}}'"
    shell           = "docker exec -it ${var.environment}-<user>-<vm> /bin/bash"
    logs            = "docker logs ${var.environment}-<user>-<vm>  # Example: docker logs ${var.environment}-rafael-control"
    stop_all        = "docker stop $(docker ps -q --filter 'name=${var.environment}-')"
    remove_all      = "docker rm $(docker ps -aq --filter 'name=${var.environment}-')"
  }
}