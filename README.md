# 🏗️ VM Infrastructure with Docker & Terraform

Infraestrutura completa de VMs simuladas com Docker, seguindo as melhores práticas de isolamento de segurança e organização de código Terraform.

## 🏛️ Arquitetura

```
terraform/
├── environments/           # 🌍 Configurações por ambiente
│   ├── dev/               #     Desenvolvimento
│   ├── staging/           #     Homologação
│   └── prod/              #     Produção
├── modules/               # 📦 Módulos reutilizáveis
│   └── vm-infrastructure/ #     Infraestrutura de VMs
├── secrets/               # 🔐 Gestão de secrets organizados
│   ├── templates/         #     Templates públicos
│   ├── environments/      #     Secrets por ambiente
│   └── backups/           #     Backups automáticos
├── scripts/               # 🔧 Scripts de automação
├── cloud-init/           # ☁️ Templates de configuração
├── ansible/              # 📋 Playbooks de configuração
├── docker/               # 🐳 Dockerfiles
└── docs/                 # 📚 Documentação
```

## 🔒 Modelo de Segurança

### 🛡️ **Isolamento por Usuário**

- **Rede isolada** para cada usuário (192.168.X.0/24)
- **Apenas 2 pontos de acesso externo** por usuário:
  - **SSH Gateway** (porta 2221+)
  - **VPN Server** (porta 51820+)

### 🔐 **VMs Internas Protegidas**

- **Sem acesso direto à internet**
- Acesso apenas via SSH Gateway ou VPN
- Comunicação interna livre dentro da subnet

```
┌─────────────────────────────────────────────────────────┐
│                    USUÁRIO: rafael                      │
├─────────────────────────────────────────────────────────┤
│  Rede: 192.168.10.0/24                                 │
│                                                         │
│  ┌─────────────────┐  ┌─────────────────┐              │
│  │   SSH Gateway   │  │   VPN Server    │  ← Internet  │
│  │ (192.168.10.5)  │  │ (192.168.10.6)  │              │
│  │ Porto: 2221     │  │ Porto: 2222     │              │
│  │                 │  │ VPN: 51820/UDP  │              │
│  └─────────────────┘  └─────────────────┘              │
│           │                     │                       │
│           └─────────┬───────────┘                       │
│                     │                                   │
│  ┌─────────────────┐ │ ┌─────────────────┐              │
│  │   Control VM    │ │ │    Worker VMs   │  ← Isoladas │
│  │ (192.168.10.10) │ │ │ (192.168.10.20+)│              │
│  │ Porto: 2223     │ │ │ Porto: 2224+    │              │
│  └─────────────────┘   └─────────────────┘              │
└─────────────────────────────────────────────────────────┘
```

## 🚀 Início Rápido

### **1. Configuração Inicial**

```bash
# Verificar dependências e configurar secrets
make setup

# OU fazer passo a passo:
make check-deps         # Verificar dependências
make secrets-create      # Criar arquivo de secrets
make secrets-load        # Carregar para terraform.tfvars
```

### **2. Infraestrutura**

```bash
# Planejar mudanças
make plan

# Aplicar infraestrutura
make apply

# Verificar status
make status
```

### **3. Acesso às VMs**

```bash
# SSH no gateway
make ssh USER=rafael VM=ssh_gateway

# SSH na VM de controle
make ssh USER=rafael VM=control

# SSH em worker VM
make ssh USER=rafael VM=vm1
```

## 📋 Comandos Principais

### 🔒 **Secrets Management**

```bash
make secrets-create      # Criar arquivo de secrets criptografado
make secrets-edit        # Editar secrets existentes
make secrets-load        # Carregar secrets para Terraform
make secrets-validate    # Validar configuração
make secrets-rotate      # Rotacionar senha do vault
make secrets-genkeys     # Gerar chaves WireGuard
```

### 🚀 **Infraestrutura**

```bash
make plan               # Planejar mudanças
make apply              # Aplicar infraestrutura
make destroy            # Destruir infraestrutura
make tf-output          # Ver outputs
make tf-validate        # Validar configuração
```

### 🐳 **Docker Management**

```bash
make docker-status      # Status dos containers
make docker-logs CONTAINER=dev-rafael-ssh-gateway
make docker-shell CONTAINER=dev-rafael-control
make docker-stop-all    # Parar todos os containers
make docker-clean       # Limpeza completa
```

### 🛠️ **Utilities**

```bash
make ssh USER=rafael VM=control  # SSH em VM específica
make list-vms                    # Listar VMs disponíveis
make inventory                   # Ver inventário Ansible
make security-matrix             # Matriz de segurança
make info                        # Informações do projeto
```

## 🔧 Configuração

### **Secrets (secrets/environments/ENVIRONMENT/secrets.yml)**

Os secrets são organizados por ambiente para melhor separação. Use os comandos do Makefile para gerenciá-los:

```bash
# Criar secrets para desenvolvimento
make secrets-create

# Editar secrets existentes
make secrets-edit

# Carregar secrets para terraform.tfvars
make secrets-load
```

**Estrutura do arquivo de secrets:**

```yaml
---
ssh_authorized_keys:
  - "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI... user@host"

default_ansible_password: "sua_senha_super_segura_2024!"

user_passwords:
  rafael: "senha_específica_do_ambiente"
```

📚 **Para mais detalhes**: [secrets/README.md](secrets/README.md)

### **Usuários (terraform.tfvars)**

```hcl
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
```

## 🌍 Ambientes

```bash
# Desenvolvimento (padrão)
make env-dev
make apply

# Staging
make env-staging
make apply

# Produção
make env-prod
make apply
```

## 📦 Estrutura Modular

### **Module: vm-infrastructure**

- **Input**: Configuração de usuários e VMs
- **Output**: Infraestrutura Docker + Ansible inventory
- **Features**: Isolamento, cloud-init, redes por usuário

### **Environments**

- **dev**: Desenvolvimento local
- **staging**: Homologação
- **prod**: Produção

## 🔐 Segurança

### ✅ **Protegido**

- ✅ `secrets/environments/*/secrets.yml` - Criptografado com ansible-vault
- ✅ `terraform.tfvars` - No .gitignore
- ✅ Variáveis marcadas como `sensitive = true`
- ✅ Backups automáticos com timestamp
- ✅ Separação por ambiente (dev/staging/prod)

### ❌ **Nunca Commitar**

- ❌ `secrets/environments/*/secrets.yml` - Secrets criptografados
- ❌ `secrets/.vault_pass` - Senha do vault
- ❌ `environments/*/terraform.tfvars` - Variáveis do Terraform
- ❌ `secrets/backups/` - Backups automáticos
- ❌ `*.env` - Arquivos de ambiente

### 🚨 **Emergência**

```bash
make emergency-stop     # Parada completa de emergência
make secrets-rotate     # Rotacionar senhas
make backup            # Backup completo
```

## 📚 Documentação

- **[SECRETS.md](SECRETS.md)** - Guia completo de secrets management
- **[modules/vm-infrastructure/README.md](modules/vm-infrastructure/README.md)** - Documentação do módulo
- **[docs/PROCESS.md](docs/PROCESS.md)** - Processo de desenvolvimento

## 🛟 Troubleshooting

### **Erro: "ansible-vault not found"**

```bash
brew install ansible
# ou
pip install ansible
```

### **Erro: "yq not found"**

```bash
brew install yq
```

### **Erro: "Wrong password"**

```bash
make secrets-rotate     # Trocar senha do vault
```

### **Containers não iniciam**

```bash
make docker-clean       # Limpeza completa
make apply              # Recriar infraestrutura
```

### **SSH não conecta**

```bash
make docker-status      # Verificar containers
make list-vms          # Verificar portas
make logs              # Ver logs do sistema
```

## 🎯 Próximos Passos

1. **Configurar secrets**: `make secrets-create`
2. **Aplicar infraestrutura**: `make apply`
3. **Acessar VMs**: `make ssh USER=rafael VM=control`
4. **Configurar VPN**: Ver logs do VPN server
5. **Automatizar com Ansible**: Use o inventory gerado

---

**⚡ Quick Start**: `make quick-start`  
**📋 Ajuda**: `make help`  
**ℹ️ Info**: `make info`
