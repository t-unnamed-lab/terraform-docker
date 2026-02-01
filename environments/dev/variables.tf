# Nome do Dockerfile usado para construir a imagem da VM
variable "dockerfile_base_name" {
  description = "Nome do Dockerfile usado para construir a imagem da VM"
  type        = string
  default     = "Dockerfile.vm"
}

# Nome local da imagem gerada a partir do Dockerfile.vm
variable "image_name" {
  description = "Nome local da imagem gerada a partir do Dockerfile.vm"
  type        = string
  default     = "vm-sim:latest"
}

# Configurações de usuários com suas redes isoladas
variable "users" {
  description = "Configuração de usuários com suas VMs e redes isoladas"
  type = map(object({
    subnet_cidr = string
    gateway     = string
    
    # Pontos de acesso externo (únicos com acesso ao mundo)
    external_access = object({
      ssh_gateway = object({
        ssh_port = number
        cpus     = optional(number, 1)
        memory   = optional(string, "1g")
      })
      vpn_server = object({
        ssh_port   = number
        vpn_port   = optional(number, 51820)
        cpus       = optional(number, 1)
        memory     = optional(string, "1g")
      })
    })
    
    # VMs internas (sem acesso externo direto)
    internal_vms = map(object({
      ssh_port = number
      cpus     = optional(number, 1)
      memory   = optional(string, "1g")
    }))
  }))
  default = {
    rafael = {
      subnet_cidr = "192.168.10.0/24"
      gateway     = "192.168.10.1"
      
      external_access = {
        ssh_gateway = { ssh_port = 2221, cpus = 1, memory = "1g" }
        vpn_server  = { ssh_port = 2222, vpn_port = 51820, cpus = 1, memory = "1g" }
      }
      
      internal_vms = {
        control = { ssh_port = 2223, cpus = 2, memory = "2g" }
        vm1     = { ssh_port = 2224, cpus = 1, memory = "1g" }
        vm2     = { ssh_port = 2225, cpus = 1, memory = "1g" }
      }
    }
  }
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

# Variáveis de secrets carregadas do ansible-vault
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

variable "cloud_init_prefix" {
  description = "Prefixo CIDR para o IP dos containers"
  type        = number
  default     = 24
}

variable "cloud_init_gateway" {
  description = "Gateway IPv4 configurado pelo cloud-init"
  type        = string
  default     = "198.18.100.1"
}

variable "cloud_init_dns_servers" {
  description = "Servidores DNS configurados pelo cloud-init"
  type        = list(string)
  default     = ["1.1.1.1", "8.8.8.8"]
}
