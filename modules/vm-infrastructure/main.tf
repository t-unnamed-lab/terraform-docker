# =============================================================================
# VM INFRASTRUCTURE MODULE
# =============================================================================
# 
# Este módulo fornece infraestrutura de VMs isoladas com Docker,
# incluindo SSH Gateway, VPN Server e VMs internas por usuário.
#
# =============================================================================

terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.0"
    }
  }
}

locals {
  cloud_init_dir = "${abspath(path.root)}/../../cloud-init/rendered"
  
  # Flatten external access VMs (Control + VPN Server)
  external_access_vms = merge([
    for user_name, user_config in var.users : merge(
      # Control VM (se definido)
      user_config.external_access.control != null ? {
        "${user_name}-control" = {
          user_name    = user_name
          vm_name      = "control"
          vm_type      = "external"
          service_type = "control"
          ssh_port     = user_config.external_access.control.ssh_port
          cpus         = user_config.external_access.control.cpus
          memory       = user_config.external_access.control.memory
          subnet_cidr  = user_config.subnet_cidr
          gateway      = user_config.gateway
          ip_address   = cidrhost(user_config.subnet_cidr, 10)  # Control sempre no IP .10
          has_external_access = true
        }
      } : {},
      
      # VPN Server
      {
        "${user_name}-vpn-server" = {
          user_name    = user_name
          vm_name      = "vpn-server"
          vm_type      = "external"
          service_type = "vpn-server"
          ssh_port     = user_config.external_access.vpn_server.ssh_port
          vpn_port     = user_config.external_access.vpn_server.vpn_port
          cpus         = user_config.external_access.vpn_server.cpus
          memory       = user_config.external_access.vpn_server.memory
          subnet_cidr  = user_config.subnet_cidr
          gateway      = user_config.gateway
          ip_address   = cidrhost(user_config.subnet_cidr, 6)  # VPN Server sempre no IP .6
          has_external_access = true
        }
      }
    )
  ]...)
  
  # Flatten internal VMs (sem acesso externo, sem portas mapeadas)
  internal_vms = merge([
    for user_name, user_config in var.users : {
      for vm_name, vm_config in user_config.internal_vms :
      "${user_name}-${vm_name}" => {
        user_name    = user_name
        vm_name      = vm_name
        vm_type      = "internal"
        service_type = vm_name == "firewall" ? "firewall" : "worker"
        cpus         = vm_config.cpus
        memory       = vm_config.memory
        subnet_cidr  = user_config.subnet_cidr
        gateway      = user_config.gateway
        # IP assignment: firewall=.5, others start at .20
        ip_address   = vm_name == "firewall" ? cidrhost(user_config.subnet_cidr, 5) : cidrhost(user_config.subnet_cidr, 20 + index([for k, v in user_config.internal_vms : k if k != "firewall"], vm_name))
        has_external_access = false
      }
    }
  ]...)
  
  # All VMs combined
  all_vms = merge(local.external_access_vms, local.internal_vms)
}

# Cloud-init templates
resource "local_file" "cloud_init_user_data" {
  for_each = local.all_vms

  filename = "${local.cloud_init_dir}/${each.key}/user-data"
  content = templatefile(
    each.value.service_type == "vpn-server" ? 
      "${path.root}/../../cloud-init/templates/vpn-server-data.tmpl" : 
      "${path.root}/../../cloud-init/templates/user-data.tmpl",
    merge(
      {
        hostname            = each.key
        domain              = var.cloud_init_domain
        timezone            = var.cloud_init_timezone
        ssh_authorized_keys = var.cloud_init_ssh_authorized_keys
        interface           = var.cloud_init_interface
        ip_address          = each.value.ip_address
        prefix              = split("/", each.value.subnet_cidr)[1]
        gateway             = each.value.gateway
        dns_servers         = var.cloud_init_dns_servers
        default_ansible_password = var.default_ansible_password
      },
      # Adicionar variáveis específicas para VPN se necessário
      each.value.service_type == "vpn-server" ? {
        vpn_port        = lookup(each.value, "vpn_port", 51820)
        vpn_private_key = "PLACEHOLDER_PRIVATE_KEY"  # Será gerado depois
        vpn_public_key  = "PLACEHOLDER_PUBLIC_KEY"   # Será gerado depois
      } : {}
    )
  )

  directory_permission = "0755"
  file_permission      = "0644"
}

resource "local_file" "cloud_init_meta_data" {
  for_each = local.all_vms

  filename = "${local.cloud_init_dir}/${each.key}/meta-data"
  content = templatefile("${path.root}/../../cloud-init/templates/meta-data.tmpl", {
    hostname    = each.key
    instance_id = each.key
  })

  directory_permission = "0755"
  file_permission      = "0644"
}

# Docker image for VMs
resource "docker_image" "vm" {
  name = var.image_name

  build {
    context    = "${path.root}/../../docker"
    dockerfile = var.dockerfile_base_name
  }
}

# Shared volume for SSH keys
resource "docker_volume" "ansible_ssh_keys" {
  name = "${var.environment}-ansible-ssh-keys"
}

# Docker networks - one per user (isolated)
resource "docker_network" "user_networks" {
  for_each = var.users
  
  name = "${var.environment}-${each.key}-network"

  ipam_config {
    subnet  = each.value.subnet_cidr
    gateway = each.value.gateway
  }
}

# Docker containers for all VMs
resource "docker_container" "vms" {
  for_each = local.all_vms

  name     = "${var.environment}-${each.key}"
  hostname = each.key
  image    = docker_image.vm.image_id

  privileged    = true
  cgroupns_mode = "host"
  stop_signal   = "SIGRTMIN+3"
  tty           = true
  stdin_open    = true

  # Resource limits (simplified memory conversion)
  cpu_set = each.value.cpus > 1 ? "0-${each.value.cpus - 1}" : "0"
  memory  = each.value.memory == "1g" ? 1024 : (each.value.memory == "2g" ? 2048 : 1024)

  # SSH Port apenas para VMs com acesso externo
  dynamic "ports" {
    for_each = each.value.vm_type == "external" ? [1] : []
    content {
      internal = 22
      external = each.value.ssh_port
    }
  }

  # VPN Port apenas para servidores VPN
  dynamic "ports" {
    for_each = each.value.service_type == "vpn-server" ? [1] : []
    content {
      internal = lookup(each.value, "vpn_port", 51820)
      external = lookup(each.value, "vpn_port", 51820)
      protocol = "udp"
    }
  }

  tmpfs = {
    "/run"      = ""
    "/run/lock" = ""
  }

  mounts {
    target    = "/sys/fs/cgroup"
    source    = "/sys/fs/cgroup"
    type      = "bind"
    read_only = false
  }

  mounts {
    target    = "/var/lib/cloud/seed/nocloud"
    source    = "${local.cloud_init_dir}/${each.key}"
    type      = "bind"
    read_only = true
  }

  mounts {
    target    = "/home/ansible/.ssh"
    source    = docker_volume.ansible_ssh_keys.name
    type      = "volume"
    read_only = false
  }

  # Connect to user's isolated network
  networks_advanced {
    name         = docker_network.user_networks[each.value.user_name].name
    ipv4_address = each.value.ip_address
  }

  depends_on = [
    local_file.cloud_init_user_data,
    local_file.cloud_init_meta_data,
  ]
}