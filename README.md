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
│   ├── manage-layers.sh   #     Gestão de camadas (SHARED/USER)
│   └── migrate-to-layers.sh #   Migração para arquitetura em camadas
├── layers/                # 📊 Docker Stacks organizados
│   ├── shared-lab-compose.yml    # Stack compartilhada
│   ├── user-template-compose.yml # Template de usuários
│   └── users/             #     Stacks específicas de usuários
├── cloud-init/           # ☁️ Templates de configuração
├── ansible/              # 📋 Playbooks de configuração
├── docker/               # 🐳 Dockerfiles
└── docs/                 # 📚 Documentação
    ├── LAYERED_ARCHITECTURE.md  # Arquitetura em camadas
    └── USER_EXAMPLE.md          # Exemplo de configuração de usuário
```

## 🔄 Nova Arquitetura em Camadas

### 📊 **Sistema de Camadas**

- **SHARED Layer** (172.20.x.x): Recursos compartilhados entre todos os usuários
- **USER Layer** (192.168.x.x): Recursos isolados por usuário
- **Segmentos**: Separação entre `infra` e `application`
- **Docker Stacks**: Organização por `shared-lab` e `user-<nome>`

### 🚀 **Comandos Principais**

```bash
# Migrar para arquitetura em camadas
make layer-migrate

# Deploy da camada compartilhada
make layer-deploy-shared

# Deploy da camada de um usuário
make layer-deploy-user USER=rafael

# Status das camadas
make layer-status
```

Consulte [docs/LAYERED_ARCHITECTURE.md](docs/LAYERED_ARCHITECTURE.md) para documentação completa.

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

### **Opção 1: Arquitetura Tradicional (VM por VM)**

```bash
# Configuração inicial
make setup

# Planejar e aplicar
make plan
make apply

# Acessar VMs
make ssh USER=rafael VM=control
```

### **Opção 2: Nova Arquitetura em Camadas (Recomendado)**

```bash
# 1. Configuração inicial (se ainda não feita)
make setup

# 2. Migrar para arquitetura em camadas
make layer-migrate

# 3. Deploy da camada compartilhada
make layer-deploy-shared

# 4. Deploy da camada de usuário
make layer-deploy-user USER=rafael

# 5. Verificar status
make layer-status
```

## 🔄 Migração para Camadas

### **Status da Migração**

```bash
# Verificar se pode migrar
make layer-migrate-status

# Exemplo de saída:
# Docker Swarm Status: inactive
# Current Infrastructure: Traditional VMs running
# Layer Architecture: Not deployed
# Migration Status: Ready to migrate
```

### **Processo de Migração**

```bash
# Fazer backup e migrar
make layer-migrate

# Verificar resultado
make layer-status

# Se precisar reverter
make layer-rollback
```

## 📋 Comandos Principais

### 📊 **Gestão de Camadas**

```bash
make layer-status           # Status de todas as camadas
make layer-deploy-shared    # Deploy camada compartilhada
make layer-deploy-user USER=rafael  # Deploy camada usuário
make layer-destroy-user USER=rafael # Destruir camada usuário
make layer-ssh LAYER=shared SEGMENT=infra VM=vm1  # SSH em VM
```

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
