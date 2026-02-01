output "ansible_inventory" {
  value = {
    all = {
      hosts = [for name in keys(var.users) : "vm-${name}"]
    }
    _meta = {
      hostvars = {
        for name, cfg in var.users :
        "vm-${name}" => {
          ansible_host     = cfg.ipv4
          ansible_port     = cfg.ssh_port
          ansible_user     = "ansible"
          ansible_password = "ansible"
        }
      }
    }
  }
}

output "container_ips" {
  value = {
    for name, cfg in var.users :
    "vm-${name}" => cfg.ipv4
  }
}
