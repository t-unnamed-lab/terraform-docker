# Secrets Management Structure

Esta pasta contém toda a gestão de secrets do projeto, organizada por ambiente e responsabilidades.

## 📁 Estrutura

```
secrets/
├── .vault_pass              # 🔒 Senha do vault (não commitar)
├── templates/               # 📋 Templates públicos
│   └── secrets.yml.example  #     Exemplo de configuração
├── environments/            # 🌍 Secrets por ambiente
│   ├── dev/                 #     Desenvolvimento
│   │   └── secrets.yml      #     🔒 Secrets criptografados
│   ├── staging/             #     Homologação
│   │   └── secrets.yml      #     🔒 Secrets criptografados
│   └── prod/                #     Produção
│       └── secrets.yml      #     🔒 Secrets criptografados
└── backups/                 # 💾 Backups automáticos
    ├── secrets.yml.backup.*
    └── terraform.tfvars.backup.*
```

## 🔐 Segurança

### ✅ Protegido (Versionado)

- `templates/` - Templates públicos sem dados sensíveis
- `README.md` - Documentação da estrutura

### ❌ Não Versionado (.gitignore)

- `environments/*/secrets.yml` - Secrets criptografados
- `.vault_pass` - Senha do vault
- `backups/` - Backups automáticos

## 🚀 Uso

### Criar Secrets para um Ambiente

```bash
# Desenvolvimento (padrão)
make secrets-create

# Staging
ENVIRONMENT=staging make secrets-create

# Produção
ENVIRONMENT=prod make secrets-create
```

### Editar Secrets

```bash
# Desenvolvimento
make secrets-edit

# Outros ambientes
ENVIRONMENT=staging make secrets-edit
ENVIRONMENT=prod make secrets-edit
```

### Carregar Secrets

```bash
# Carrega secrets do ambiente atual para terraform.tfvars
make secrets-load

# Ambiente específico
ENVIRONMENT=staging make secrets-load
```

## 🔧 Comandos Disponíveis

| Comando                 | Descrição               | Ambiente                      |
| ----------------------- | ----------------------- | ----------------------------- |
| `make secrets-create`   | Criar secrets           | `$ENVIRONMENT` (default: dev) |
| `make secrets-edit`     | Editar secrets          | `$ENVIRONMENT`                |
| `make secrets-load`     | Carregar para Terraform | `$ENVIRONMENT`                |
| `make secrets-validate` | Validar secrets         | `$ENVIRONMENT`                |
| `make secrets-rotate`   | Rotacionar senha vault  | Todos                         |
| `make secrets-backup`   | Backup manual           | `$ENVIRONMENT`                |

## 📋 Template de Secrets

O arquivo `templates/secrets.yml.example` contém a estrutura padrão:

```yaml
---
# Chaves SSH (OBRIGATÓRIO)
ssh_authorized_keys:
  - "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAI... user@host"

# Senha do Ansible (OBRIGATÓRIO)
default_ansible_password: "sua_senha_super_segura_2024!"

# Configurações específicas por ambiente
user_passwords:
  rafael: "senha_específica_do_ambiente"

# Tokens de API por ambiente
api_tokens:
  docker_registry: "token_do_ambiente"
  monitoring_key: "chave_do_ambiente"
```

## 🔄 Workflow

1. **Criar secrets**: `make secrets-create`
2. **Editar conforme necessário**: `make secrets-edit`
3. **Carregar para Terraform**: `make secrets-load`
4. **Aplicar infraestrutura**: `make apply`

## 🚨 Emergência

### Secrets Comprometidos

```bash
# 1. Rotacionar senha do vault
make secrets-rotate

# 2. Recriar secrets
make secrets-create

# 3. Atualizar infraestrutura
make apply
```

### Recuperar de Backup

```bash
# Listar backups disponíveis
ls secrets/backups/

# Restaurar backup (substituir TIMESTAMP)
cp secrets/backups/secrets.yml.backup.TIMESTAMP secrets/environments/dev/secrets.yml
```

## 🔍 Troubleshooting

### Erro: "ansible-vault: command not found"

```bash
brew install ansible
```

### Erro: "Wrong password"

```bash
# Verificar senha ou rotacionar
make secrets-rotate
```

### Arquivo corrompido

```bash
# Usar backup mais recente
ls -la secrets/backups/
cp secrets/backups/secrets.yml.backup.MAIS_RECENTE secrets/environments/dev/secrets.yml
```

---

**📚 Documentação Principal**: [../README.md](../README.md)  
**🔒 Guia de Segurança**: [../docs/02-secrets.md](../docs/02-secrets.md)
