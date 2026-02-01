provider "docker" {}

locals {
  cloud_init_dir = "${abspath(path.module)}/cloud-init/rendered"
}

resource "local_file" "cloud_init_user_data" {
  for_each = var.users

  filename = "${local.cloud_init_dir}/${each.key}/user-data"
  content = templatefile("${path.module}/cloud-init/templates/user-data.tmpl", {
    hostname             = "vm-${each.key}"
    domain               = var.cloud_init_domain
    timezone             = var.cloud_init_timezone
    ssh_authorized_keys  = var.cloud_init_ssh_authorized_keys
    interface            = var.cloud_init_interface
    ip_address           = each.value.ipv4
    prefix               = var.cloud_init_prefix
    gateway              = var.cloud_init_gateway
    dns_servers          = var.cloud_init_dns_servers
  })

  directory_permission = "0755"
  file_permission      = "0644"
}

resource "local_file" "cloud_init_meta_data" {
  for_each = var.users

  filename = "${local.cloud_init_dir}/${each.key}/meta-data"
  content = templatefile("${path.module}/cloud-init/templates/meta-data.tmpl", {
    hostname    = "vm-${each.key}"
    instance_id = "vm-${each.key}"
  })

  directory_permission = "0755"
  file_permission      = "0644"
}

resource "docker_image" "vm" {
  name = var.image_name

  build {
    context    = "${path.module}/docker"
    dockerfile = var.dockerfile_base_name
  }
}

resource "docker_volume" "ansible_ssh_keys" {
  name = "ansible_ssh_keys"
}

resource "docker_network" "lab" {
  name = "lab_network"

  ipam_config {
    subnet = var.network_subnet
  }
}

resource "docker_container" "vm" {
  for_each = var.users

  name     = "vm-${each.key}"
  hostname = "vm-${each.key}"
  image    = docker_image.vm.image_id

  privileged    = true
  cgroupns_mode = "host"
  stop_signal   = "SIGRTMIN+3"
  tty           = true
  stdin_open    = true

  ports {
    internal = 22
    external = each.value.ssh_port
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

  networks_advanced {
    name         = docker_network.lab.name
    ipv4_address = each.value.ipv4
  }

  depends_on = [
    local_file.cloud_init_user_data,
    local_file.cloud_init_meta_data,
  ]
}
