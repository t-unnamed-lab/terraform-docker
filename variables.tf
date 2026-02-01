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

# Subnet para a rede dos containers (bridge)
variable "network_subnet" {
  description = "Subnet para a rede dos containers (bridge)"
  type        = string
  default     = "198.18.100.0/24"
}

# Mapa usuario -> configuracao do container
variable "users" {
  description = "Mapa usuario -> configuracao do container"
  type = map(object({
    ssh_port = number
    ipv4     = string
  }))
  default = {
    alice = { ssh_port = 2221, ipv4 = "198.18.100.81" }
    bob   = { ssh_port = 2222, ipv4 = "198.18.100.82" }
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
  default     = []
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
