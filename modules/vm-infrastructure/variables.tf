# =============================================================================
# VM INFRASTRUCTURE MODULE - VARIABLES
# =============================================================================

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "dockerfile_base_name" {
  description = "Nome do Dockerfile usado para construir a imagem da VM"
  type        = string
  default     = "Dockerfile.vm"
}

variable "image_name" {
  description = "Nome local da imagem gerada a partir do Dockerfile.vm"
  type        = string
  default     = "vm-sim:latest"
}

variable "users" {
  description = "Configuração de usuários com suas VMs e redes isoladas"
  type = map(object({
    subnet_cidr = string
    gateway     = string
    
    # Pontos de acesso externo (únicos com acesso ao mundo)
    external_access = object({
      control = optional(object({
        ssh_port = number
        cpus     = optional(number, 1)
        memory   = optional(string, "1g")
      }))
      vpn_server = object({
        ssh_port   = number
        vpn_port   = optional(number, 51820)
        cpus       = optional(number, 1)
        memory     = optional(string, "1g")
      })
    })
    
    # VMs internas (sem acesso externo direto)
    internal_vms = map(object({
      cpus     = optional(number, 1)
      memory   = optional(string, "1g")
    }))
  }))
}

variable "cloud_init_domain" {
  description = "Dominio usado para gerar o FQDN no cloud-init"
  type        = string
  default     = "lab.local"
}

variable "cloud_init_timezone" {
  description = "Timezone aplicada pelo cloud-init"
  type        = string
  default     = "UTC"
}

variable "cloud_init_ssh_authorized_keys" {
  description = "Chaves SSH aplicadas via cloud-init (para o usuario ansible)"
  type        = list(string)
  sensitive   = true  # Marcar como sensível
  default     = []
}

variable "default_ansible_password" {
  description = "Senha padrão do usuário ansible (carregada do secrets.yml)"
  type        = string
  sensitive   = true
  default     = "ansible"  # Fallback para desenvolvimento
}

variable "user_passwords" {
  description = "Senhas específicas por usuário (carregadas do secrets.yml)"
  type        = map(string)
  sensitive   = true
  default     = {}
}

variable "api_tokens" {
  description = "Tokens de API e chaves (carregados do secrets.yml)"
  type        = map(string)
  sensitive   = true
  default     = {}
}

variable "cloud_init_interface" {
  description = "Interface de rede a ser configurada pelo cloud-init"
  type        = string
  default     = "eth0"
}

variable "cloud_init_dns_servers" {
  description = "Servidores DNS configurados pelo cloud-init"
  type        = list(string)
  default     = ["1.1.1.1", "8.8.8.8"]
}

# =============================================================================
# LAYERED INFRASTRUCTURE VARIABLES
# =============================================================================

variable "enable_layers" {
  description = "Ativar arquitetura em camadas (SHARED/USER)"
  type        = bool
  default     = false
}

variable "shared_layer" {
  description = "Configuração da camada compartilhada com segmentos dinâmicos"
  type = object({
    name = string
    group_prefix = string
    segments = map(object({
      subnet_cidr = string
      vms = map(object({
        cpus   = optional(number, 1)
        memory = optional(string, "1g")
        purpose = optional(string, "Shared service VM")
      }))
    }))
  })
  default = {
    name = "shared"
    group_prefix = "lab"
    segments = {
      infra = {
        subnet_cidr = "172.20.1.0/24"
        vms = {
          gateway = { cpus = 1, memory = "1g", purpose = "Network gateway" }
          dns     = { cpus = 1, memory = "512m", purpose = "DNS server" }
          monitor = { cpus = 1, memory = "1g", purpose = "Monitoring" }
        }
      }
      application = {
        subnet_cidr = "172.20.2.0/24"
        vms = {
          api     = { cpus = 2, memory = "2g", purpose = "API server" }
          web     = { cpus = 1, memory = "1g", purpose = "Web server" }
          cache   = { cpus = 1, memory = "512m", purpose = "Cache service" }
        }
      }
      data = {
        subnet_cidr = "172.20.3.0/24"
        vms = {
          database = { cpus = 2, memory = "4g", purpose = "Database server" }
          backup   = { cpus = 1, memory = "1g", purpose = "Backup service" }
        }
      }
    }
  }
}

variable "user_layers" {
  description = "Configuração das camadas de usuário com segmentos dinâmicos"
  type = map(object({
    user_id = number
    group_prefix = string
    segments = map(object({
      subnet_cidr = string
      vms = map(object({
        cpus   = optional(number, 1)
        memory = optional(string, "1g")
        purpose = optional(string, "User VM")
      }))
    }))
  }))
  default = {
    rafael = {
      user_id = 10
      group_prefix = "rafael-lab"
      segments = {
        infra = {
          subnet_cidr = "192.168.50.0/24"  # Mudei para evitar conflito
          vms = {
            control   = { cpus = 2, memory = "2g", purpose = "Control node" }
            firewall  = { cpus = 1, memory = "1g", purpose = "Firewall/Router" }
            storage   = { cpus = 1, memory = "1g", purpose = "Storage node" }
          }
        }
        application = {
          subnet_cidr = "192.168.150.0/24"  # Mudei para evitar conflito
          vms = {
            webapp    = { cpus = 2, memory = "2g", purpose = "Web application" }
            api       = { cpus = 1, memory = "1g", purpose = "API service" }
            worker    = { cpus = 1, memory = "1g", purpose = "Background worker" }
          }
        }
        dev = {
          subnet_cidr = "192.168.200.0/24"
          vms = {
            devbox    = { cpus = 2, memory = "4g", purpose = "Development environment" }
            testbed   = { cpus = 1, memory = "2g", purpose = "Testing environment" }
          }
        }
      }
    }
  }
}

variable "wireguard_private_key" {
  description = "WireGuard private key for VPN servers"
  type        = string
  default     = "secret_key_placeholder"
  sensitive   = true
}

variable "wireguard_public_key" {
  description = "WireGuard public key for VPN servers"
  type        = string
  default     = "public_key_placeholder"
}