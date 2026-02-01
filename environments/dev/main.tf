# =============================================================================
# DEVELOPMENT ENVIRONMENT - VM INFRASTRUCTURE
# =============================================================================

provider "docker" {}

module "vm_infrastructure" {
  source = "../../modules/vm-infrastructure"
  
  environment = "dev"
  
  # Infraestrutura tradicional
  users                          = var.users
  cloud_init_domain             = var.cloud_init_domain
  cloud_init_timezone           = var.cloud_init_timezone
  cloud_init_ssh_authorized_keys = var.cloud_init_ssh_authorized_keys
  cloud_init_interface          = var.cloud_init_interface
  cloud_init_dns_servers        = var.cloud_init_dns_servers
  default_ansible_password      = var.default_ansible_password
  user_passwords                = var.user_passwords
  api_tokens                    = var.api_tokens
  wireguard_private_key         = var.wireguard_private_key
  wireguard_public_key          = var.wireguard_public_key
  
  # Arquitetura em camadas
  enable_layers = var.enable_layers
  shared_layer  = var.shared_layer
  user_layers   = var.user_layers
}
