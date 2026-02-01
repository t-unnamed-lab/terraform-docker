# =============================================================================
# MAKEFILE - VM Infrastructure Management
# =============================================================================
# 
# Este Makefile fornece comandos para gerenciar a infraestrutura de VMs
# com Terraform, Ansible Vault e Docker seguindo as boas práticas.
#
# Uso:
#   make help           # Mostrar ajuda
#   make setup          # Configuração inicial completa
#   make secrets        # Gerenciar secrets
#   make plan           # Planejar infraestrutura  
#   make apply          # Aplicar infraestrutura
#   make destroy        # Destruir infraestrutura
#
# =============================================================================

.PHONY: help setup secrets plan apply destroy clean status ssh logs shell
.DEFAULT_GOAL := help

# Variáveis
ENVIRONMENT ?= dev
ENV_DIR := environments/$(ENVIRONMENT)
SECRETS_SCRIPT := scripts/load-secrets.sh
HIERARCHICAL_SECRETS_SCRIPT := scripts/load-secrets-hierarchical.sh
MANAGE_SCRIPT := manage.sh

# Configuração Ansible Vault para uso automático
export ANSIBLE_VAULT_PASSWORD_FILE := $(PWD)/secrets/.vault_pass

# Cores para output
GREEN := \033[0;32m
YELLOW := \033[1;33m
RED := \033[0;31m
BLUE := \033[0;34m
NC := \033[0m

# =============================================================================
# TARGETS PRINCIPAIS
# =============================================================================

help: ## 📋 Mostrar ajuda com todos os comandos disponíveis
	@echo ""
	@echo "$(BLUE)🏗️  VM Infrastructure Management$(NC)"
	@echo "$(BLUE)=====================================$(NC)"
	@echo ""
	@echo "$(GREEN)📋 Setup e Configuração:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?##.*📋/ {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)🔒 Secrets Management:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?##.*🔒/ {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)🚀 Infraestrutura:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?##.*🚀/ {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)� Camadas (SHARED/USER):$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?##.*[📊🏗️💥🔄📋🔙🔗]/ {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)🐳 Docker Management:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?##.*🐳/ {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(GREEN)🛠️  Utilities:$(NC)"
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?##.*🛠️/ {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}' $(MAKEFILE_LIST)
	@echo ""
	@echo "$(BLUE)Exemplos:$(NC)"
	@echo "  make setup                    # Configuração inicial completa"
	@echo "  make secrets-create           # Criar arquivo de secrets"
	@echo "  make plan                     # Verificar mudanças"
	@echo "  make apply                    # Aplicar infraestrutura"
	@echo "  make layer-migrate            # Migrar para camadas"
	@echo "  make layer-deploy-shared      # Deploy camada compartilhada"
	@echo "  make layer-deploy-user USER=rafael  # Deploy camada usuário"
	@echo "  make ssh USER=rafael VM=control     # SSH na VM"
	@echo ""

setup: check-deps secrets-create secrets-load ## 📋 Configuração inicial completa (dependências + secrets + terraform)
	@echo "$(GREEN)✅ Setup completo! Próximos passos:$(NC)"
	@echo "  1. make plan     # Verificar planejamento"
	@echo "  2. make apply    # Aplicar infraestrutura"

check-deps: ## 📋 Verificar dependências necessárias (ansible, yq, terraform, docker)
	@echo "$(BLUE)🔍 Verificando dependências...$(NC)"
	@command -v terraform >/dev/null 2>&1 || (echo "$(RED)❌ terraform não encontrado!$(NC)" && exit 1)
	@command -v docker >/dev/null 2>&1 || (echo "$(RED)❌ docker não encontrado!$(NC)" && exit 1)
	@command -v ansible-vault >/dev/null 2>&1 || (echo "$(RED)❌ ansible-vault não encontrado! (brew install ansible)$(NC)" && exit 1)
	@command -v yq >/dev/null 2>&1 || (echo "$(RED)❌ yq não encontrado! (brew install yq)$(NC)" && exit 1)
	@echo "$(GREEN)✅ Todas as dependências estão disponíveis!$(NC)"

# =============================================================================
# SECRETS MANAGEMENT
# =============================================================================

secrets-create: ## 🔒 Criar novo arquivo de secrets criptografado
	@echo "$(BLUE)🔐 Criando arquivo de secrets...$(NC)"
	@chmod +x $(SECRETS_SCRIPT)
	@$(SECRETS_SCRIPT) create

secrets-edit: ## 🔒 Editar arquivo de secrets existente
	@echo "$(BLUE)✏️  Editando secrets...$(NC)"
	@$(SECRETS_SCRIPT) edit

secrets-load: ## 🔒 Carregar secrets para terraform.tfvars
	@echo "$(BLUE)📥 Carregando secrets...$(NC)"
	@$(SECRETS_SCRIPT) load

secrets-validate: ## 🔒 Validar arquivo de secrets
	@echo "$(BLUE)✅ Validando secrets...$(NC)"
	@$(SECRETS_SCRIPT) validate

secrets-rotate: ## 🔒 Rotacionar senha do vault
	@echo "$(BLUE)🔄 Rotacionando senha do vault...$(NC)"
	@$(SECRETS_SCRIPT) rotate

secrets-genkeys: ## 🔒 Gerar chaves WireGuard
	@echo "$(BLUE)🔑 Gerando chaves WireGuard...$(NC)"
	@$(SECRETS_SCRIPT) genkeys

secrets-backup: ## 🔒 Criar backup dos secrets
	@echo "$(BLUE)💾 Criando backup dos secrets...$(NC)"
	@mkdir -p secrets/backups

# =============================================================================
# HIERARCHICAL SECRETS MANAGEMENT (ALL + USER)
# =============================================================================

secrets-hierarchical-create: ## 🔒 Criar arquivos hierárquicos (all + user)
	@echo "$(BLUE)🏗️  Criando estrutura hierárquica de secrets...$(NC)"
	@chmod +x $(HIERARCHICAL_SECRETS_SCRIPT)
	@$(HIERARCHICAL_SECRETS_SCRIPT) create

secrets-edit-all: ## 🔒 Editar configurações globais (all)
	@echo "$(BLUE)🌍 Editando configurações globais (all)...$(NC)"
	@$(HIERARCHICAL_SECRETS_SCRIPT) edit all

secrets-edit-user: ## 🔒 Editar configurações por usuário
	@echo "$(BLUE)👤 Editando configurações por usuário...$(NC)"
	@$(HIERARCHICAL_SECRETS_SCRIPT) edit user

secrets-load-hierarchical: ## 🔒 Carregar secrets hierárquicos para terraform.tfvars
	@echo "$(BLUE)📥 Carregando secrets hierárquicos...$(NC)"
	@$(HIERARCHICAL_SECRETS_SCRIPT) load
	@cp secrets/environments/$(ENVIRONMENT)/secrets.yml secrets/backups/secrets.yml.backup.$$(date +%Y%m%d_%H%M%S) 2>/dev/null || true
	@echo "$(GREEN)✅ Backup criado!$(NC)"

# =============================================================================
# TERRAFORM OPERATIONS
# =============================================================================

tf-init: ## 🚀 Inicializar Terraform
	@echo "$(BLUE)🔧 Inicializando Terraform...$(NC)"
	@cd $(ENV_DIR) && terraform init

tf-plan: secrets-load tf-init ## 🚀 Planejar mudanças na infraestrutura
	@echo "$(BLUE)📋 Planejando mudanças...$(NC)"
	@cd $(ENV_DIR) && terraform plan

tf-apply: secrets-load tf-init ## 🚀 Aplicar infraestrutura
	@echo "$(BLUE)🚀 Aplicando infraestrutura...$(NC)"
	@cd $(ENV_DIR) && terraform apply -auto-approve

tf-destroy: ## 🚀 Destruir toda a infraestrutura
	@echo "$(RED)💥 Destruindo infraestrutura...$(NC)"
	@echo "$(YELLOW)⚠️  Esta operação é irreversível!$(NC)"
	@cd $(ENV_DIR) && terraform destroy -auto-approve

tf-output: ## 🚀 Mostrar outputs do Terraform
	@echo "$(BLUE)📊 Outputs da infraestrutura:$(NC)"
	@cd $(ENV_DIR) && terraform output

tf-refresh: ## 🚀 Atualizar estado do Terraform
	@echo "$(BLUE)🔄 Atualizando estado...$(NC)"
	@cd $(ENV_DIR) && terraform refresh

tf-validate: ## 🚀 Validar configuração do Terraform
	@echo "$(BLUE)✅ Validando configuração...$(NC)"
	@cd $(ENV_DIR) && terraform validate

# Aliases para facilitar
plan: tf-plan ## 🚀 Alias para tf-plan
apply: tf-apply ## 🚀 Alias para tf-apply  
destroy: tf-destroy ## 🚀 Alias para tf-destroy

# =============================================================================
# DOCKER MANAGEMENT
# =============================================================================

docker-status: ## 🐳 Status de todos os containers
	@echo "$(BLUE)🐳 Status dos containers:$(NC)"
	@docker ps --filter 'name=$(ENVIRONMENT)-' --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'

docker-logs: ## 🐳 Ver logs de um container (uso: make docker-logs CONTAINER=dev-rafael-ssh-gateway)
	@echo "$(BLUE)📋 Logs do container $(CONTAINER):$(NC)"
	@docker logs -f $(CONTAINER)

docker-shell: ## 🐳 Acessar shell de um container (uso: make docker-shell CONTAINER=dev-rafael-ssh-gateway)
	@echo "$(BLUE)💻 Acessando shell do container $(CONTAINER):$(NC)"
	@docker exec -it $(CONTAINER) /bin/bash

docker-stop-all: ## 🐳 Parar todos os containers do ambiente
	@echo "$(BLUE)🛑 Parando todos os containers...$(NC)"
	@docker stop $$(docker ps -q --filter 'name=$(ENVIRONMENT)-') 2>/dev/null || echo "Nenhum container rodando"

docker-remove-all: ## 🐳 Remover todos os containers do ambiente
	@echo "$(BLUE)🗑️  Removendo todos os containers...$(NC)"
	@docker rm $$(docker ps -aq --filter 'name=$(ENVIRONMENT)-') 2>/dev/null || echo "Nenhum container para remover"

docker-clean: docker-stop-all docker-remove-all ## 🐳 Limpeza completa (parar + remover containers)
	@echo "$(BLUE)🧹 Removendo networks e volumes órfãos...$(NC)"
	@docker network prune -f
	@docker volume prune -f
	@echo "$(GREEN)✅ Limpeza completa realizada!$(NC)"

# =============================================================================
# LAYERED INFRASTRUCTURE MANAGEMENT
# =============================================================================

layer-status: ## 📊 Status das camadas Terraform (não Docker Stacks)
	@echo "$(BLUE)📊 Status das camadas de infraestrutura:$(NC)"
	@cd $(ENV_DIR) && terraform output layers_enabled >/dev/null 2>&1 && \
		echo "Layers enabled: $$(terraform output -raw layers_enabled 2>/dev/null || echo 'false')" && \
		if [ "$$(terraform output -raw layers_enabled 2>/dev/null || echo 'false')" = "true" ]; then \
			echo "$(GREEN)✅ Camadas ativadas via Terraform$(NC)"; \
			terraform output shared_layer 2>/dev/null | head -20; \
		else \
			echo "$(YELLOW)⚠️  Camadas não ativadas. Use 'make enable-layers' para ativar$(NC)"; \
		fi

enable-layers: ## 🔄 Ativar arquitetura em camadas via Terraform
	@echo "$(BLUE)🔄 Ativando arquitetura em camadas...$(NC)"
	@echo "$(YELLOW)Esta operação irá:$(NC)"
	@echo "  1. Ativar enable_layers = true"
	@echo "  2. Aplicar infraestrutura em camadas via Terraform"
	@echo "  3. Manter infraestrutura tradicional coexistindo"
	@echo ""
	@read -p "Continuar? [y/N]: " -n 1 -r; echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		cd $(ENV_DIR) && \
		grep -q "enable_layers = true" terraform.tfvars || echo 'enable_layers = true' >> terraform.tfvars && \
		terraform plan && \
		terraform apply -auto-approve; \
	else \
		echo "$(YELLOW)Operação cancelada.$(NC)"; \
	fi

disable-layers: ## ❌ Desativar arquitetura em camadas
	@echo "$(RED)❌ Desativando arquitetura em camadas...$(NC)"
	@echo "$(YELLOW)⚠️  Esta operação irá remover todas as VMs das camadas!$(NC)"
	@read -p "Confirmar? [y/N]: " -n 1 -r; echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		cd $(ENV_DIR) && \
		sed -i '' '/enable_layers = true/d' terraform.tfvars && \
		terraform plan && \
		terraform apply -auto-approve; \
	else \
		echo "$(YELLOW)Operação cancelada.$(NC)"; \
	fi

layer-ssh: ## 🔗 SSH em uma VM das camadas (uso: make layer-ssh LAYER=shared SEGMENT=infra VM=vm1)
ifndef LAYER
	@echo "$(RED)❌ Especifique a camada: make layer-ssh LAYER=shared SEGMENT=infra VM=vm1$(NC)"
	@exit 1
endif
ifndef SEGMENT  
	@echo "$(RED)❌ Especifique o segmento: make layer-ssh LAYER=shared SEGMENT=infra VM=vm1$(NC)"
	@exit 1
endif
ifndef VM
	@echo "$(RED)❌ Especifique a VM: make layer-ssh LAYER=shared SEGMENT=infra VM=vm1$(NC)"
	@exit 1
endif
	@echo "$(BLUE)🔗 Conectando via SSH: $(LAYER)-$(SEGMENT)-$(VM)$(NC)"
	@if [ "$(LAYER)" = "shared" ]; then \
		docker exec -it dev-shared-$(SEGMENT)-$(VM) /bin/bash; \
	else \
		docker exec -it dev-$(LAYER)-$(SEGMENT)-$(VM) /bin/bash; \
	fi

# =============================================================================
# SSH E ACESSO ÀS VMs
# =============================================================================

ssh: ## 🛠️ SSH em uma VM (uso: make ssh USER=rafael VM=control)
ifndef USER
	@echo "$(RED)❌ Especifique o usuário: make ssh USER=rafael VM=control$(NC)"
	@exit 1
endif
ifndef VM
	@echo "$(RED)❌ Especifique a VM: make ssh USER=rafael VM=control$(NC)"
	@exit 1
endif
	@echo "$(BLUE)🔗 Conectando via SSH: $(USER)-$(VM)$(NC)"
	@PORT=$$(cd $(ENV_DIR) && terraform output -json ssh_commands | jq -r '.$(USER).$(VM)' | grep -o '[0-9]*'); \
	if [ "$$PORT" != "null" ] && [ -n "$$PORT" ]; then \
		ssh -p $$PORT ansible@localhost; \
	else \
		echo "$(RED)❌ VM não encontrada ou porta não disponível$(NC)"; \
	fi

ssh-gateway: ## 🛠️ SSH no gateway de um usuário (uso: make ssh-gateway USER=rafael)
ifndef USER
	@echo "$(RED)❌ Especifique o usuário: make ssh-gateway USER=rafael$(NC)"
	@exit 1
endif
	@$(MAKE) ssh USER=$(USER) VM=ssh_gateway

list-vms: ## 🛠️ Listar todas as VMs disponíveis
	@echo "$(BLUE)📋 VMs disponíveis:$(NC)"
	@cd $(ENV_DIR) && terraform output -json user_infrastructure 2>/dev/null | jq -r 'to_entries[] | "\(.key):" as $$user | .value.external_access, .value.internal_vms | to_entries[] | "  \($$user) \(.key)"' || echo "Execute 'make apply' primeiro"

# =============================================================================
# MANAGEMENT E UTILITIES
# =============================================================================

status: docker-status ## 🛠️ Status geral da infraestrutura

inventory: ## 🛠️ Mostrar inventário Ansible
	@echo "$(BLUE)📋 Inventário Ansible:$(NC)"
	@cd $(ENV_DIR) && terraform output -json ansible_inventory 2>/dev/null | jq . || echo "Execute 'make apply' primeiro"

security-matrix: ## 🛠️ Mostrar matriz de segurança
	@echo "$(BLUE)🔐 Matriz de segurança:$(NC)"
	@cd $(ENV_DIR) && terraform output -json security_summary 2>/dev/null | jq . || echo "Execute 'make apply' primeiro"

logs: ## 🛠️ Script de gerenciamento com logs (alias para ./manage.sh logs)
	@echo "$(BLUE)📋 Logs do sistema:$(NC)"
	@chmod +x $(MANAGE_SCRIPT) && ./$(MANAGE_SCRIPT) logs

manage: ## 🛠️ Acessar script de gerenciamento interativo
	@echo "$(BLUE)🛠️  Acessando script de gerenciamento...$(NC)"
	@chmod +x $(MANAGE_SCRIPT) && ./$(MANAGE_SCRIPT)

clean: docker-clean ## 🛠️ Limpeza completa do ambiente
	@echo "$(BLUE)🧹 Limpeza completa...$(NC)"
	@rm -rf $(ENV_DIR)/.terraform* 2>/dev/null || true
	@rm -rf cloud-init/rendered/* 2>/dev/null || true
	@echo "$(GREEN)✅ Ambiente limpo!$(NC)"

backup: secrets-backup ## 🛠️ Backup completo
	@echo "$(BLUE)💾 Criando backup completo...$(NC)"
	@mkdir -p backups
	@tar czf backups/terraform-backup-$$(date +%Y%m%d_%H%M%S).tar.gz \
		--exclude='.terraform*' \
		--exclude='terraform.tfvars' \
		--exclude='secrets.yml' \
		--exclude='cloud-init/rendered' \
		. || true
	@echo "$(GREEN)✅ Backup criado em backups/$(NC)"

update-docs: ## 🛠️ Atualizar documentação
	@echo "$(BLUE)📚 Atualizando documentação...$(NC)"
	@terraform-docs markdown table $(ENV_DIR) > $(ENV_DIR)/README.md 2>/dev/null || \
		echo "terraform-docs não encontrado, documentação manual necessária"

# =============================================================================
# DEVELOPMENT E TESTING
# =============================================================================

test-secrets: secrets-validate secrets-load ## 🧪 Testar configuração de secrets
	@echo "$(BLUE)🧪 Testando secrets...$(NC)"
	@cd $(ENV_DIR) && terraform validate
	@echo "$(GREEN)✅ Secrets testados com sucesso!$(NC)"

test-plan: test-secrets tf-plan ## 🧪 Teste completo de planejamento
	@echo "$(GREEN)✅ Teste de planejamento realizado!$(NC)"

lint: ## 🧪 Verificar formatação do código Terraform
	@echo "$(BLUE)🔍 Verificando formatação...$(NC)"
	@cd $(ENV_DIR) && terraform fmt -check -recursive
	@echo "$(GREEN)✅ Formatação verificada!$(NC)"

fmt: ## 🧪 Formatar código Terraform
	@echo "$(BLUE)📝 Formatando código...$(NC)"
	@cd $(ENV_DIR) && terraform fmt -recursive
	@echo "$(GREEN)✅ Código formatado!$(NC)"

# =============================================================================
# ENVIRONMENT MANAGEMENT
# =============================================================================

env-dev: ## 🌍 Mudar para ambiente dev
	$(eval ENVIRONMENT := dev)
	@echo "$(GREEN)🏗️  Ambiente definido para: $(ENVIRONMENT)$(NC)"

env-staging: ## 🌍 Mudar para ambiente staging  
	$(eval ENVIRONMENT := staging)
	@echo "$(GREEN)🏗️  Ambiente definido para: $(ENVIRONMENT)$(NC)"

env-prod: ## 🌍 Mudar para ambiente prod
	$(eval ENVIRONMENT := prod)
	@echo "$(RED)⚠️  ATENÇÃO: Ambiente PRODUÇÃO selecionado!$(NC)"

show-env: ## 🌍 Mostrar ambiente atual
	@echo "$(BLUE)🌍 Ambiente atual: $(ENVIRONMENT)$(NC)"
	@echo "$(BLUE)📂 Diretório: $(ENV_DIR)$(NC)"

# =============================================================================
# TARGETS ESPECIAIS
# =============================================================================

.PHONY: quick-start
quick-start: ## ⚡ Início rápido (setup + plan + apply)
	@echo "$(GREEN)⚡ Início Rápido da Infraestrutura$(NC)"
	@echo "$(YELLOW)Este comando fará:$(NC)"
	@echo "  1. Setup inicial"
	@echo "  2. Planejamento"  
	@echo "  3. Aplicação da infraestrutura"
	@echo ""
	@read -p "Continuar? [y/N]: " -n 1 -r; echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		$(MAKE) setup && $(MAKE) plan && $(MAKE) apply; \
	else \
		echo "$(YELLOW)Operação cancelada.$(NC)"; \
	fi

.PHONY: emergency-stop  
emergency-stop: ## 🚨 Parada de emergência (parar + destruir tudo)
	@echo "$(RED)🚨 PARADA DE EMERGÊNCIA$(NC)"
	@echo "$(RED)Esta operação irá:$(NC)"
	@echo "  1. Parar todos os containers"
	@echo "  2. Destruir a infraestrutura"
	@echo "  3. Limpar recursos Docker"
	@echo ""
	@read -p "$(RED)CONFIRMAR PARADA DE EMERGÊNCIA? [y/N]: $(NC)" -n 1 -r; echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		$(MAKE) docker-stop-all && $(MAKE) destroy && $(MAKE) clean; \
	else \
		echo "$(YELLOW)Operação cancelada.$(NC)"; \
	fi

# =============================================================================
# INFORMAÇÕES E DEBUG
# =============================================================================

info: show-env ## ℹ️ Mostrar informações do projeto
	@echo ""
	@echo "$(BLUE)📋 Informações do Projeto$(NC)"
	@echo "$(BLUE)===========================$(NC)"
	@echo "Ambiente atual: $(ENVIRONMENT)"
	@echo "Diretório env:  $(ENV_DIR)"
	@echo "Script secrets: $(SECRETS_SCRIPT)"
	@echo "Script manage:  $(MANAGE_SCRIPT)"
	@echo ""
	@echo "$(GREEN)📁 Estrutura de Arquivos:$(NC)"
	@echo "secrets.yml           - ❌ Secrets criptografados (não commit)"
	@echo "$(ENV_DIR)/terraform.tfvars   - ❌ Variáveis Terraform (não commit)"
	@echo "$(ENV_DIR)/terraform.tfvars.example - ✅ Template público"
	@echo "modules/              - ✅ Módulos Terraform reutilizáveis"
	@echo "scripts/              - ✅ Scripts de automação"
	@echo "cloud-init/           - ✅ Templates de configuração"
	@echo ""

# Aliases práticos
plan: tf-plan ## 🚀 Alias para tf-plan
apply: tf-apply ## 🚀 Alias para tf-apply  
destroy: tf-destroy ## 🚀 Alias para tf-destroy
secrets: secrets-edit ## 🔒 Alias para secrets-edit

version: ## ℹ️ Mostrar versões das ferramentas
	@echo "$(BLUE)🔧 Versões das Ferramentas:$(NC)"
	@echo "Terraform: $$(terraform version -json | jq -r '.terraform_version')"
	@echo "Docker:    $$(docker --version | cut -d ' ' -f3 | tr -d ',')"
	@echo "Ansible:   $$(ansible --version | head -n1 | cut -d ' ' -f3)"
	@echo "Make:      $$(make --version | head -n1 | cut -d ' ' -f3)"

# =============================================================================
# SECURITY CHECKS
# =============================================================================

security-check: ## 🔒 Verificar se há dados sensíveis expostos
	@echo "$(BLUE)🔍 Verificando segurança...$(NC)"
	@echo "$(YELLOW)🔍 Procurando por dados sensíveis expostos...$(NC)"
	@if grep -r "password\|key\|secret\|token" environments/ --exclude="*.example" --exclude-dir=".terraform" 2>/dev/null; then \
		echo "$(RED)⚠️  DADOS SENSÍVEIS ENCONTRADOS!$(NC)"; \
		echo "$(YELLOW)Execute: make secrets-cleanup$(NC)"; \
	else \
		echo "$(GREEN)✅ Nenhum dado sensível encontrado!$(NC)"; \
	fi

secrets-cleanup: ## 🔒 Remover dados sensíveis expostos e recriar com vault
	@echo "$(YELLOW)🧹 Limpando dados sensíveis expostos...$(NC)"
	@echo "$(BLUE)1. Removendo terraform.tfvars com dados expostos...$(NC)"
	@rm -f $(ENV_DIR)/terraform.tfvars
	@echo "$(BLUE)2. Recreando terraform.tfvars limpo...$(NC)"
	@cp $(ENV_DIR)/terraform.tfvars.example $(ENV_DIR)/terraform.tfvars
	@echo "$(GREEN)✅ Limpeza concluída!$(NC)"
	@echo "$(YELLOW)📋 Próximos passos:$(NC)"
	@echo "  1. make secrets-create   # Criar secrets criptografados"
	@echo "  2. make secrets-load     # Carregar secrets no Terraform"
	@echo "  3. git status            # Verificar que só arquivos seguros estão staged"

audit-security: ## 🔒 Auditoria completa de segurança
	@echo "$(BLUE)🔐 Auditoria de Segurança$(NC)"
	@echo "=================================="
	@echo ""
	@echo "$(BLUE)1. Verificando .gitignore...$(NC)"
	@if grep -q "terraform.tfvars" .gitignore && grep -q "secrets/" .gitignore; then \
		echo "$(GREEN)✅ .gitignore configurado corretamente$(NC)"; \
	else \
		echo "$(RED)❌ .gitignore precisa de ajustes$(NC)"; \
	fi
	@echo ""
	@echo "$(BLUE)2. Verificando arquivos de secrets...$(NC)"
	@if [ -f "$(VAULT_PASS_FILE)" ]; then \
		echo "$(GREEN)✅ Arquivo de senha do vault encontrado$(NC)"; \
	else \
		echo "$(RED)❌ Arquivo de senha do vault não encontrado$(NC)"; \
	fi
	@if [ -f "secrets/environments/$(ENVIRONMENT)/secrets.yml" ]; then \
		echo "$(GREEN)✅ Arquivo de secrets criptografado encontrado$(NC)"; \
		if ansible-vault view secrets/environments/$(ENVIRONMENT)/secrets.yml --vault-password-file=$(VAULT_PASS_FILE) >/dev/null 2>&1; then \
			echo "$(GREEN)✅ Secrets podem ser decriptados$(NC)"; \
		else \
			echo "$(RED)❌ Erro ao decriptar secrets$(NC)"; \
		fi \
	else \
		echo "$(YELLOW)⚠️  Arquivo de secrets não encontrado$(NC)"; \
		echo "    Execute: make secrets-create"; \
	fi
	@echo ""
	@echo "$(BLUE)3. Verificando terraform.tfvars...$(NC)"
	@if [ -f "$(ENV_DIR)/terraform.tfvars" ]; then \
		if grep -q "CONFIGURE_VIA_ANSIBLE_VAULT\|make secrets-load" $(ENV_DIR)/terraform.tfvars; then \
			echo "$(GREEN)✅ terraform.tfvars está seguro (placeholders)$(NC)"; \
		else \
			echo "$(RED)❌ terraform.tfvars pode conter dados sensíveis$(NC)"; \
			echo "    Execute: make secrets-cleanup"; \
		fi \
	else \
		echo "$(YELLOW)⚠️  terraform.tfvars não encontrado$(NC)"; \
		echo "    Execute: make secrets-load"; \
	fi
