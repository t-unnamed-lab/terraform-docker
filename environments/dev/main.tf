# =============================================================================
# DEVELOPMENT ENVIRONMENT - VM INFRASTRUCTURE
# =============================================================================

terraform {
  required_version = ">= 1.0"
  
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {}

module "vm_infrastructure" {
  source = "../../modules/vm-infrastructure"
  
  environment = "dev"
  
  users                          = var.users
  cloud_init_domain             = var.cloud_init_domain
  cloud_init_timezone           = var.cloud_init_timezone
  cloud_init_ssh_authorized_keys = var.cloud_init_ssh_authorized_keys
  cloud_init_interface          = var.cloud_init_interface
  cloud_init_dns_servers        = var.cloud_init_dns_servers
  default_ansible_password      = var.default_ansible_password
  user_passwords                = var.user_passwords
  api_tokens                    = var.api_tokens
}
