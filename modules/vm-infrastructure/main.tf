# =============================================================================
# VM INFRASTRUCTURE MODULE - LAYERED ARCHITECTURE WITH DYNAMIC SEGMENTS
# =============================================================================

# Variáveis locais para configuração dinâmica
locals {
  # Diretórios cloud-init organizados
  cloud_init_dir = abspath("${path.root}/../../cloud-init/rendered")
  
  # Flatten external access VMs (com acesso externo, com portas mapeadas)
  external_access_vms = merge([
    for user_name, user_config in var.users : {
      for vm_name, vm_config in user_config.external_access :
      "${user_name}-${vm_name}" => {
        user_name    = user_name
        vm_name      = vm_name
        vm_type      = "external"
        service_type = vm_name == "vpn_server" ? "vpn-server" : "gateway"
        ssh_port     = vm_config.ssh_port
        vpn_port     = vm_name == "vpn_server" ? vm_config.vpn_port : null
        cpus         = vm_config.cpus
        memory       = vm_config.memory
        subnet_cidr  = user_config.subnet_cidr
        gateway      = user_config.gateway
        ip_address   = vm_name == "vpn_server" ? cidrhost(user_config.subnet_cidr, 6) : cidrhost(user_config.subnet_cidr, 10)
        has_external_access = true
      }
    }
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
        vpn_port     = null  # Internal VMs não têm VPN
        cpus         = vm_config.cpus
        memory       = vm_config.memory
        subnet_cidr  = user_config.subnet_cidr
        gateway      = user_config.gateway
        ip_address   = vm_name == "firewall" ? cidrhost(user_config.subnet_cidr, 5) : cidrhost(user_config.subnet_cidr, 20 + index([for k, v in user_config.internal_vms : k if k != "firewall"], vm_name))
        has_external_access = false
      }
    }
  ]...)
  
  # All VMs combined
  all_vms = merge(local.external_access_vms, local.internal_vms)
}

# =============================================================================
# TRADITIONAL INFRASTRUCTURE (quando enable_layers = false ou coexistindo)
# =============================================================================

# Cloud-init template file selection based on service type
locals {
  cloud_init_templates = {
    "vpn-server" = "${path.root}/../../cloud-init/templates/vpn-server-data.tmpl"
    "firewall"   = "${path.root}/../../cloud-init/templates/firewall-data.tmpl"
    "coredns"    = "${path.root}/../../cloud-init/templates/coredns-data.tmpl"
    "gateway"    = "${path.root}/../../cloud-init/templates/user-data.tmpl"
    "worker"     = "${path.root}/../../cloud-init/templates/user-data.tmpl"
  }
}

# Cloud-init templates
resource "local_file" "cloud_init_user_data" {
  for_each = local.all_vms

  filename = "${local.cloud_init_dir}/${each.key}/user-data"
  content = templatefile(
    lookup(local.cloud_init_templates, each.value.service_type, "${path.root}/../../cloud-init/templates/user-data.tmpl"),
    merge(
      {
        hostname     = each.key
        fqdn         = "${each.key}.${var.cloud_init_domain}"
        domain       = var.cloud_init_domain
        timezone     = var.cloud_init_timezone
        users        = [{
          name = "ansible"
          groups = "sudo"
          shell = "/bin/bash"
          sudo = "ALL=(ALL) NOPASSWD:ALL"
          lock_passwd = false
          passwd = each.value.has_external_access ? var.default_ansible_password : "$6$rounds=4096$J8Zd2Z3a$YourHashedPasswordHere"
          ssh_authorized_keys = var.cloud_init_ssh_authorized_keys
        }]
        packages     = ["curl", "wget", "vim", "htop", "net-tools", "openssh-server", "python3", "python3-pip"]
        interface    = var.cloud_init_interface
        ip_address   = each.value.ip_address
        prefix       = split("/", each.value.subnet_cidr)[1]
        gateway      = each.value.gateway
        dns_servers  = var.cloud_init_dns_servers
        ssh_authorized_keys = var.cloud_init_ssh_authorized_keys
        default_ansible_password = var.default_ansible_password
      },
      # VPN server specific vars
      each.value.service_type == "vpn-server" ? {
        vpn_port = each.value.vpn_port
        vpn_subnet = "10.0.0.0/24"
        vpn_private_key = var.wireguard_private_key
        vpn_public_key = var.wireguard_public_key
      } : {},
      # Firewall specific vars
      each.value.service_type == "firewall" ? {
        tenant_name       = each.value.user_name
        tenant_network    = each.value.subnet_cidr
        vpn_network       = "10.0.0.0/24"
        control_ip        = cidrhost(each.value.subnet_cidr, 10)
        vpn_ip            = cidrhost(each.value.subnet_cidr, 6)
        external_interface = var.cloud_init_interface
      } : {},
      # CoreDNS specific vars
      each.value.service_type == "coredns" ? {
        tenant_name    = each.value.user_name
        tenant_domain  = "${each.value.user_name}.${var.cloud_init_domain}"
        reverse_zone   = "${join(".", reverse(split(".", split("/", each.value.subnet_cidr)[0])))}.in-addr.arpa"
        control_ip     = cidrhost(each.value.subnet_cidr, 10)
        vpn_ip         = cidrhost(each.value.subnet_cidr, 6)
        firewall_ip    = cidrhost(each.value.subnet_cidr, 5)
      } : {}
    )
  )
}

resource "local_file" "cloud_init_meta_data" {
  for_each = local.all_vms

  filename = "${local.cloud_init_dir}/${each.key}/meta-data"
  content = templatefile("${path.root}/../../cloud-init/templates/meta-data.tmpl", {
    instance_id = each.key
    hostname    = each.key
  })
}

# Docker volume para chaves SSH do Ansible
resource "docker_volume" "ansible_ssh_keys" {
  name   = "${var.environment}-ansible-ssh-keys"
  driver = "local"
}

# Docker image para VMs
resource "docker_image" "vm" {
  name         = var.image_name
  keep_locally = true

  build {
    context    = "${path.root}/../.."
    dockerfile = "docker/${var.dockerfile_base_name}"
  }
}

# Redes de usuário
resource "docker_network" "user_networks" {
  for_each = var.users

  name   = "${var.environment}-${each.key}-network"
  driver = "bridge"
  
  ipam_config {
    subnet  = each.value.subnet_cidr
    gateway = each.value.gateway
  }
}

# Contêineres de VMs tradicional
resource "docker_container" "vms" {
  for_each = local.all_vms
  
  name     = "${var.environment}-${each.key}"
  hostname = each.key
  image    = docker_image.vm.image_id
  
  privileged = true
  tty        = true
  stdin_open = true
  cgroupns_mode = "host"
  stop_signal = "SIGRTMIN+3"
  
  cpu_set = each.value.cpus == 1 ? "0" : "0-${each.value.cpus - 1}"
  memory  = parseint(regex("([0-9]+)", each.value.memory)[0], 10) * (endswith(each.value.memory, "g") ? 1024 : 1)
  
  networks_advanced {
    name         = docker_network.user_networks[each.value.user_name].name
    ipv4_address = each.value.ip_address
  }
  
  # Portas mapeadas apenas para VMs com acesso externo
  dynamic "ports" {
    for_each = each.value.has_external_access ? [each.value.ssh_port] : []
    content {
      internal = 22
      external = ports.value
      ip       = "0.0.0.0"
      protocol = "tcp"
    }
  }
  
  # Porta VPN para VPN servers
  dynamic "ports" {
    for_each = each.value.vpn_port != null ? [each.value.vpn_port] : []
    content {
      internal = each.value.vpn_port
      external = each.value.vpn_port
      ip       = "0.0.0.0"
      protocol = "udp"
    }
  }
  
  tmpfs = {
    "/run"      = null
    "/run/lock" = null
  }
  
  mounts {
    source = "/sys/fs/cgroup"
    target = "/sys/fs/cgroup"
    type   = "bind"
  }
  
  mounts {
    source = docker_volume.ansible_ssh_keys.name
    target = "/home/ansible/.ssh"
    type   = "volume"
  }
  
  mounts {
    source = "${local.cloud_init_dir}/${each.key}"
    target = "/var/lib/cloud/seed/nocloud"
    type   = "bind"
    read_only = true
  }
}

# =============================================================================
# LAYERED INFRASTRUCTURE - DYNAMIC SEGMENTS
# =============================================================================

# Redes dinâmicas para camada compartilhada
resource "docker_network" "shared_networks" {
  for_each = var.enable_layers ? var.shared_layer.segments : tomap({})
  
  name   = "${var.shared_layer.group_prefix}_${each.key}"
  driver = "bridge"
  
  ipam_config {
    subnet  = each.value.subnet_cidr
    gateway = cidrhost(each.value.subnet_cidr, 1)
  }
  
  labels {
    label = "layer"
    value = "shared"
  }
  
  labels {
    label = "group"
    value = var.shared_layer.group_prefix
  }
  
  labels {
    label = "segment"
    value = each.key
  }
}

# Redes dinâmicas para camadas de usuário
resource "docker_network" "user_layer_networks" {
  for_each = var.enable_layers ? toset(flatten([
    for user_name, user_config in var.user_layers : [
      for segment_name, segment_config in user_config.segments :
      "${user_name}_${segment_name}"
    ]
  ])) : toset([])
  
  name   = "${var.user_layers[split("_", each.value)[0]].group_prefix}_${split("_", each.value)[1]}"
  driver = "bridge"
  
  ipam_config {
    subnet  = var.user_layers[split("_", each.value)[0]].segments[split("_", each.value)[1]].subnet_cidr
    gateway = cidrhost(var.user_layers[split("_", each.value)[0]].segments[split("_", each.value)[1]].subnet_cidr, 1)
  }
  
  labels {
    label = "layer"
    value = "user"
  }
  
  labels {
    label = "user"
    value = split("_", each.value)[0]
  }
  
  labels {
    label = "group"
    value = var.user_layers[split("_", each.value)[0]].group_prefix
  }
  
  labels {
    label = "segment"
    value = split("_", each.value)[1]
  }
}

# Flatten shared layer VMs dinamicamente
locals {
  shared_vms = var.enable_layers ? merge([
    for segment_name, segment_config in var.shared_layer.segments : {
      for vm_name, vm_config in segment_config.vms : "${segment_name}-${vm_name}" => {
        segment_name = segment_name
        vm_name      = vm_name
        cpus         = vm_config.cpus
        memory       = vm_config.memory
        purpose      = vm_config.purpose
        ip_address   = cidrhost(segment_config.subnet_cidr, 10 + index(keys(segment_config.vms), vm_name))
        subnet_cidr  = segment_config.subnet_cidr
      }
    }
  ]...) : tomap({})
}

# VMs da camada compartilhada dinâmica
resource "docker_container" "shared_vms" {
  for_each = local.shared_vms
  
  name     = "${var.environment}-${var.shared_layer.group_prefix}-${each.key}"
  hostname = "${var.shared_layer.group_prefix}-${each.key}"
  image    = docker_image.vm.image_id
  
  privileged = true
  tty        = true
  stdin_open = true
  
  cpu_shares = each.value.cpus * 1024
  memory     = parseint(regex("([0-9]+)", each.value.memory)[0], 10) * (endswith(each.value.memory, "g") ? 1024 : 1)
  
  networks_advanced {
    name         = docker_network.shared_networks[each.value.segment_name].name
    ipv4_address = each.value.ip_address
  }
  
  labels {
    label = "layer"
    value = "shared"
  }
  
  labels {
    label = "group"
    value = var.shared_layer.group_prefix
  }
  
  labels {
    label = "segment"
    value = each.value.segment_name
  }
  
  labels {
    label = "purpose"
    value = each.value.purpose
  }
  
  labels {
    label = "environment"
    value = var.environment
  }
}

# Flatten user layer VMs dinamicamente
locals {
  user_vms = var.enable_layers ? merge([
    for user_name, user_config in var.user_layers : merge([
      for segment_name, segment_config in user_config.segments : {
        for vm_name, vm_config in segment_config.vms : "${user_name}-${segment_name}-${vm_name}" => {
          user_name    = user_name
          segment_name = segment_name
          vm_name      = vm_name
          cpus         = vm_config.cpus
          memory       = vm_config.memory
          purpose      = vm_config.purpose
          group_prefix = user_config.group_prefix
          ip_address   = cidrhost(segment_config.subnet_cidr, 10 + index(keys(segment_config.vms), vm_name))
          subnet_cidr  = segment_config.subnet_cidr
        }
      }
    ]...)
  ]...) : tomap({})
}

# VMs das camadas de usuário dinâmicas
resource "docker_container" "user_vms" {
  for_each = local.user_vms
  
  name     = "${var.environment}-${each.value.group_prefix}-${each.value.segment_name}-${each.value.vm_name}"
  hostname = "${each.value.group_prefix}-${each.value.segment_name}-${each.value.vm_name}"
  image    = docker_image.vm.image_id
  
  privileged = true
  tty        = true
  stdin_open = true
  
  cpu_shares = each.value.cpus * 1024
  memory     = parseint(regex("([0-9]+)", each.value.memory)[0], 10) * (endswith(each.value.memory, "g") ? 1024 : 1)
  
  networks_advanced {
    name         = docker_network.user_layer_networks["${each.value.user_name}_${each.value.segment_name}"].name
    ipv4_address = each.value.ip_address
  }
  
  labels {
    label = "layer"
    value = "user"
  }
  
  labels {
    label = "user"
    value = each.value.user_name
  }
  
  labels {
    label = "group"
    value = each.value.group_prefix
  }
  
  labels {
    label = "segment"
    value = each.value.segment_name
  }
  
  labels {
    label = "purpose"
    value = each.value.purpose
  }
  
  labels {
    label = "environment"
    value = var.environment
  }
}
