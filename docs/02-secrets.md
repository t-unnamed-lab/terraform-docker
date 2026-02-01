# 3. Secrets (Ansible Vault + Terraform)

## 3.1 Arquivos
- `secrets/environments/<env>/secrets.yml` (vault)
- `secrets/templates/secrets.yml.example` (template)
- `environments/<env>/terraform.tfvars` (gerado)
- `secrets/.vault_pass` (senha)

## 3.2 Comandos rapidos
- Criar: `make secrets-create`
- Editar: `make secrets-edit`
- Carregar: `make secrets-load`
- Validar: `make secrets-validate`
- Rotacionar: `make secrets-rotate`

## 3.3 Hierarquico (all + user)
- Criar: `make secrets-hierarchical-create`
- Editar all: `make secrets-edit-all`
- Editar user: `make secrets-edit-user`
- Carregar: `make secrets-load-hierarchical`

## 3.4 Campos
- Obrigatorios: `ssh_authorized_keys`, `default_ansible_password`
- Opcionais: `wireguard_private_key`, `wireguard_public_key`, `wireguard_keys`, `user_passwords`, `api_tokens`

## 3.5 Nao versionar
- `secrets/environments/*/secrets.yml`
- `secrets/.vault_pass`
- `environments/*/terraform.tfvars`
- `secrets/backups/*`
