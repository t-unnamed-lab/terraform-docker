# VM Infrastructure Module

Este módulo Terraform fornece uma infraestrutura completa de VMs simuladas com Docker, incluindo:

- **Isolamento por usuário** com redes Docker separadas
- **Pontos de acesso controlados** (SSH Gateway + VPN Server por usuário)
- **VMs internas isoladas** sem acesso direto à internet
- **Configuração via cloud-init**
- **Integração com Ansible** através de inventory dinâmico

## Arquitetura

```
┌─────────────────────────────────────────────────────────┐
│                    USUÁRIO: rafael                      │
├─────────────────────────────────────────────────────────┤
│  Rede: 192.168.10.0/24                                 │
│                                                         │
│  ┌─────────────────┐  ┌─────────────────┐              │
│  │   SSH Gateway   │  │   VPN Server    │              │
│  │ (192.168.10.5)  │  │ (192.168.10.6)  │              │
│  │ Porto: 2221     │  │ Porto: 2222     │              │
│  │                 │  │ VPN: 51820/UDP  │              │
│  └─────────────────┘  └─────────────────┘              │
│           │                     │                       │
│           └─────────┬───────────┘                       │
│                     │                                   │
│  ┌─────────────────┐ │ ┌─────────────────┐              │
│  │   Control VM    │ │ │    Worker VMs   │              │
│  │ (192.168.10.10) │ │ │ (192.168.10.20+)│              │
│  │ Porto: 2223     │ │ │ Porto: 2224+    │              │
│  └─────────────────┘   └─────────────────┘              │
└─────────────────────────────────────────────────────────┘
```

## Uso do Módulo

```hcl
module "vm_infrastructure" {
  source = "../../modules/vm-infrastructure"

  environment = "dev"

  users = {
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

  cloud_init_ssh_authorized_keys = var.cloud_init_ssh_authorized_keys
  default_ansible_password      = var.default_ansible_password
}
```

## Variáveis Principais

| Nome                             | Tipo   | Descrição                       | Padrão      |
| -------------------------------- | ------ | ------------------------------- | ----------- |
| `environment`                    | string | Nome do ambiente                | `"dev"`     |
| `users`                          | map    | Configurações de usuários e VMs | -           |
| `cloud_init_ssh_authorized_keys` | list   | Chaves SSH públicas             | `[]`        |
| `default_ansible_password`       | string | Senha padrão do Ansible         | `"ansible"` |

## Outputs

- `user_infrastructure`: Detalhes completos da infraestrutura por usuário
- `security_summary`: Resumo da matriz de segurança e isolamento
- `ansible_inventory`: Inventário Ansible em formato JSON
- `container_names`: Lista de containers Docker criados
- `network_names`: Lista de redes Docker criadas

## Segurança

- **Isolamento de Rede**: Cada usuário tem sua própria rede Docker
- **Acesso Controlado**: Apenas SSH Gateway e VPN Server têm acesso externo
- **Credenciais Seguras**: Senhas gerenciadas via Ansible Vault
- **Princípio do Menor Privilégio**: VMs internas sem acesso direto à internet
