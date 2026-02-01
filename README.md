# 🚀 Infraestrutura VM com Grupos de Usuários

Infraestrutura Docker/Terraform para criar VMs organizadas por grupos de usuários com acesso via VPN.

## 🏗️ Arquitetura

### **Grupos de Usuários**

- Cada usuário tem sua própria subnet privada
- VM de controle dedicada por usuário
- VMs worker sob demanda
- Acesso apenas via VPN

### **Infraestrutura Compartilhada**

- Subnet separada para serviços de infraestrutura
- Servidor VPN (WireGuard)
- Monitoring/Logging
- Serviços comuns

### **Topologia de Rede**

```
📡 VPN Server (192.168.0.0/24)
├── 🔐 shared-vpn-server (192.168.0.10)
└── 📊 shared-monitoring (192.168.0.11)

👤 Grupo Rafael (192.168.10.0/24)
├── 🎮 rafael-rafael-control (192.168.10.10)
├── ⚙️  rafael-rafael-vm1 (192.168.10.20)
└── ⚙️  rafael-rafael-vm2 (192.168.10.21)
```

## 🛠️ Configuração

### **1. Configurar usuários e grupos**

Edite [terraform.tfvars](terraform.tfvars):

```hcl
user_groups = {
  rafael = {
    subnet_cidr = "192.168.10.0/24"
    gateway     = "192.168.10.1"
    user_config = {
      rafael = {
        control_vm = {
          ssh_port = 2221
          cpus     = 2
          memory   = "2g"
        }
        worker_vms = {
          vm1 = { ssh_port = 2222, cpus = 1, memory = "1g" }
          vm2 = { ssh_port = 2223, cpus = 1, memory = "1g" }
        }
      }
    }
  }
}
```

### **2. Configurar chaves SSH**

```hcl
cloud_init_ssh_authorized_keys = [
  "ssh-ed25519 AAAAC3... sua-chave-publica",
]
```

## 🎮 Gerenciamento

### **Script de gerenciamento:**

```bash
# Inicializar
./manage.sh init
./manage.sh apply

# Listar recursos
./manage.sh list-vms
./manage.sh status

# Conectar
./manage.sh ssh rafael-rafael-control

# VPN
./manage.sh vpn-setup
./manage.sh vpn-add-client laptop
```

## Documentacao

- `docs/PROCESS.md`

## Autor

Author: Rafael Friederick  
GitHub: [github.com/rafaelmfried](https://github.com/rafaelmfried)
