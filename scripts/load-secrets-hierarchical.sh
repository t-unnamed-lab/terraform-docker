#!/bin/bash
# =============================================================================
# SCRIPT DE GERENCIAMENTO DE SECRETS - Hierárquico (All + User)
# =============================================================================
# 
# Este script gerencia secrets hierárquicos com configurações globais (all)
# e específicas por usuário, integrando com Terraform via ansible-vault.
#
# Estrutura:
#   - group_vars_all.yml:  Configurações globais (todos os usuários)
#   - user_vars.yml:       Configurações específicas por usuário  
#   - secrets.yml:         Secrets individuais (legacy, será migrado)
#
# Uso:
#   ./scripts/load-secrets-hierarchical.sh           # Carregar todos os secrets
#   ./scripts/load-secrets-hierarchical.sh create    # Criar arquivos hierárquicos
#   ./scripts/load-secrets-hierarchical.sh edit all  # Editar configurações globais
#   ./scripts/load-secrets-hierarchical.sh edit user # Editar configurações de usuário
#
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
SECRETS_DIR="$PROJECT_DIR/secrets"
ENVIRONMENT=${ENVIRONMENT:-dev}
SECRETS_ENV_DIR="$SECRETS_DIR/environments/$ENVIRONMENT"
ENV_DIR="${PROJECT_DIR}/environments/${ENVIRONMENT}"
TFVARS_FILE="$ENV_DIR/terraform.tfvars"
VAULT_PASS_FILE="$SECRETS_DIR/.vault_pass"

# Arquivos hierárquicos
GROUP_VARS_ALL_FILE="$SECRETS_ENV_DIR/group_vars_all.yml"
USER_VARS_FILE="$SECRETS_ENV_DIR/user_vars.yml"
LEGACY_SECRETS_FILE="$SECRETS_ENV_DIR/secrets.yml"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Funções de log
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Verificar dependências
check_dependencies() {
    for cmd in ansible-vault yq jq; do
        if ! command -v "$cmd" &> /dev/null; then
            log_error "Comando '$cmd' não encontrado. Instale antes de continuar."
            exit 1
        fi
    done
}

# Verificar senha do vault
check_vault_password() {
    if [ ! -f "$VAULT_PASS_FILE" ]; then
        log_error "Arquivo de senha do vault não encontrado: $VAULT_PASS_FILE"
        log_info "Execute: echo 'sua_senha_vault' > $VAULT_PASS_FILE && chmod 600 $VAULT_PASS_FILE"
        exit 1
    fi
}

# Criar estrutura de diretórios
create_directory_structure() {
    mkdir -p "$SECRETS_ENV_DIR"
    mkdir -p "$ENV_DIR"
    mkdir -p "$SECRETS_DIR/backups"
}

# Criar arquivos hierárquicos iniciais
create_hierarchical_files() {
    log_info "Criando arquivos de configuração hierárquicos..."
    
    if [ ! -f "$GROUP_VARS_ALL_FILE" ]; then
        log_info "Arquivo group_vars_all.yml já existe. Use 'edit all' para modificar."
    fi
    
    if [ ! -f "$USER_VARS_FILE" ]; then
        log_info "Arquivo user_vars.yml já existe. Use 'edit user' para modificar."
    fi
    
    # Criptografar os arquivos
    if [ -f "$GROUP_VARS_ALL_FILE" ] && ! ansible-vault view "$GROUP_VARS_ALL_FILE" --vault-password-file="$VAULT_PASS_FILE" &>/dev/null; then
        log_info "Criptografando group_vars_all.yml..."
        ansible-vault encrypt "$GROUP_VARS_ALL_FILE" --vault-password-file="$VAULT_PASS_FILE" --encrypt-vault-id default
    fi
    
    if [ -f "$USER_VARS_FILE" ] && ! ansible-vault view "$USER_VARS_FILE" --vault-password-file="$VAULT_PASS_FILE" &>/dev/null; then
        log_info "Criptografando user_vars.yml..."
        ansible-vault encrypt "$USER_VARS_FILE" --vault-password-file="$VAULT_PASS_FILE" --encrypt-vault-id default
    fi
    
    log_success "Arquivos hierárquicos criados e criptografados!"
}

# Editar arquivos específicos
edit_file() {
    local file_type="$1"
    
    case "$file_type" in
        "all")
            log_info "Editando configurações globais (all)..."
            ansible-vault edit "$GROUP_VARS_ALL_FILE" --vault-password-file="$VAULT_PASS_FILE"
            ;;
        "user")
            log_info "Editando configurações de usuário..."
            ansible-vault edit "$USER_VARS_FILE" --vault-password-file="$VAULT_PASS_FILE"
            ;;
        *)
            log_error "Tipo de arquivo inválido. Use 'all' ou 'user'"
            exit 1
            ;;
    esac
}

# Carregar e mesclar configurações hierárquicas
load_hierarchical_secrets() {
    log_info "Carregando configurações hierárquicas para terraform.tfvars..."
    
    # Backup do terraform.tfvars existente
    if [ -f "$TFVARS_FILE" ]; then
        backup_file="$SECRETS_DIR/backups/terraform.tfvars.backup.$(date +%s)"
        cp "$TFVARS_FILE" "$backup_file"
        log_info "Backup criado: $backup_file"
    fi
    
    log_info "Decriptando e mesclando configurações..."
    
    # Criar arquivo temporário para mesclar configurações
    temp_dir=$(mktemp -d)
    all_vars_temp="$temp_dir/all_vars.yml"
    user_vars_temp="$temp_dir/user_vars.yml"
    merged_temp="$temp_dir/merged.yml"
    
    # Decriptar arquivos
    ansible-vault view "$GROUP_VARS_ALL_FILE" --vault-password-file="$VAULT_PASS_FILE" > "$all_vars_temp"
    ansible-vault view "$USER_VARS_FILE" --vault-password-file="$VAULT_PASS_FILE" > "$user_vars_temp"
    
    log_info "Criando terraform.tfvars..."
    
    # Gerar terraform.tfvars a partir das configurações hierárquicas
    cat > "$TFVARS_FILE" << 'EOF_HEADER'
# =============================================================================
# TERRAFORM VARIABLES - GENERATED FROM HIERARCHICAL ANSIBLE VAULT
# =============================================================================
# 
# Este arquivo é gerado automaticamente a partir de:
# - group_vars_all.yml (configurações globais)
# - user_vars.yml (configurações por usuário)
# 
# Para modificar:
#   ./scripts/load-secrets-hierarchical.sh edit all   # Configurações globais
#   ./scripts/load-secrets-hierarchical.sh edit user  # Configurações por usuário
#   ./scripts/load-secrets-hierarchical.sh           # Regenerar este arquivo
# 
# =============================================================================

EOF_HEADER
    
    # Extrair configurações de usuários usando yq
    echo "# Configuração de usuários com redes isoladas" >> "$TFVARS_FILE"
    echo "users = {" >> "$TFVARS_FILE"
    
    # Processar cada usuário
    for user in $(yq eval '.users | keys | .[]' "$user_vars_temp"); do
        echo "  $user = {" >> "$TFVARS_FILE"
        
        # Subnet CIDR e Gateway
        subnet_cidr=$(yq eval ".users.${user}.network.subnet_cidr" "$user_vars_temp")
        gateway=$(yq eval ".users.${user}.network.gateway" "$user_vars_temp")
        echo "    subnet_cidr = \"$subnet_cidr\"" >> "$TFVARS_FILE"
        echo "    gateway     = \"$gateway\"" >> "$TFVARS_FILE"
        echo "" >> "$TFVARS_FILE"
        
        # External access
        echo "    external_access = {" >> "$TFVARS_FILE"
        
        # Control node
        control_ssh_port=$(yq eval ".users.${user}.vms.external_access.control.ssh_port" "$user_vars_temp")
        control_cpus=$(yq eval ".users.${user}.vms.external_access.control.cpus" "$user_vars_temp")
        control_memory=$(yq eval ".users.${user}.vms.external_access.control.memory" "$user_vars_temp")
        echo "      control    = { ssh_port = $control_ssh_port, cpus = $control_cpus, memory = \"$control_memory\" }" >> "$TFVARS_FILE"
        
        # VPN server
        vpn_ssh_port=$(yq eval ".users.${user}.vms.external_access.vpn_server.ssh_port" "$user_vars_temp")
        vpn_port=$(yq eval ".users.${user}.vms.external_access.vpn_server.vpn_port" "$user_vars_temp")
        vpn_cpus=$(yq eval ".users.${user}.vms.external_access.vpn_server.cpus" "$user_vars_temp")
        vpn_memory=$(yq eval ".users.${user}.vms.external_access.vpn_server.memory" "$user_vars_temp")
        echo "      vpn_server = { ssh_port = $vpn_ssh_port, vpn_port = $vpn_port, cpus = $vpn_cpus, memory = \"$vpn_memory\" }" >> "$TFVARS_FILE"
        
        echo "    }" >> "$TFVARS_FILE"
        echo "" >> "$TFVARS_FILE"
        
        # Internal VMs
        echo "    internal_vms = {" >> "$TFVARS_FILE"
        for vm in $(yq eval ".users.${user}.vms.internal_vms | keys | .[]" "$user_vars_temp"); do
            vm_cpus=$(yq eval ".users.${user}.vms.internal_vms.${vm}.cpus" "$user_vars_temp")
            vm_memory=$(yq eval ".users.${user}.vms.internal_vms.${vm}.memory" "$user_vars_temp")
            echo "      $vm = { cpus = $vm_cpus, memory = \"$vm_memory\" }" >> "$TFVARS_FILE"
        done
        echo "    }" >> "$TFVARS_FILE"
        
        echo "  }" >> "$TFVARS_FILE"
        echo "" >> "$TFVARS_FILE"
    done
    
    echo "}" >> "$TFVARS_FILE"
    echo "" >> "$TFVARS_FILE"
    
    # Adicionar configurações globais
    echo "# Configurações globais" >> "$TFVARS_FILE"
    
    # Domain e timezone
    domain=$(yq eval '.network_config.domain' "$all_vars_temp")
    timezone=$(yq eval '.network_config.timezone' "$all_vars_temp")
    echo "cloud_init_domain = \"$domain\"" >> "$TFVARS_FILE"
    echo "cloud_init_timezone = \"$timezone\"" >> "$TFVARS_FILE"
    echo "cloud_init_interface = \"eth0\"" >> "$TFVARS_FILE"
    
    # DNS servers
    dns_servers_json=$(yq eval '.network_config.dns_servers | @json' "$all_vars_temp")
    echo "cloud_init_dns_servers = $dns_servers_json" >> "$TFVARS_FILE"
    echo "" >> "$TFVARS_FILE"
    
    # Seção de secrets
    echo "# =============================================================================" >> "$TFVARS_FILE"
    echo "# SECRETS (carregados automaticamente dos arquivos hierárquicos)" >> "$TFVARS_FILE"
    echo "# =============================================================================" >> "$TFVARS_FILE"
    echo "# ATENÇÃO: Este arquivo foi gerado automaticamente!" >> "$TFVARS_FILE"
    echo "# NÃO edite as variáveis abaixo manualmente!" >> "$TFVARS_FILE"
    echo "" >> "$TFVARS_FILE"
    
    # SSH authorized keys
    ssh_keys_json=$(yq eval '.ssh_config.authorized_keys | @json' "$all_vars_temp")
    echo "cloud_init_ssh_authorized_keys = $ssh_keys_json" >> "$TFVARS_FILE"
    echo "" >> "$TFVARS_FILE"
    
    # Default ansible password
    default_password=$(yq eval '.ssh_config.default_password' "$all_vars_temp")
    echo "default_ansible_password = \"$default_password\"" >> "$TFVARS_FILE"
    echo "" >> "$TFVARS_FILE"
    
    # WireGuard keys placeholder
    echo "wireguard_private_key = \"secret_key_placeholder\"" >> "$TFVARS_FILE"
    echo "wireguard_public_key = \"public_key_placeholder\"" >> "$TFVARS_FILE"
    echo "" >> "$TFVARS_FILE"
    
    # User passwords
    echo "user_passwords = {" >> "$TFVARS_FILE"
    for user in $(yq eval '.users | keys | .[]' "$user_vars_temp"); do
        user_password=$(yq eval ".users.${user}.passwords.user_password" "$user_vars_temp")
        echo "  \"$user\": \"$user_password\"" >> "$TFVARS_FILE"
    done
    echo "}" >> "$TFVARS_FILE"
    echo "" >> "$TFVARS_FILE"
    
    # API tokens globais
    echo "api_tokens = {" >> "$TFVARS_FILE"
    for token_key in $(yq eval '.global_api_tokens | keys | .[]' "$all_vars_temp"); do
        token_value=$(yq eval ".global_api_tokens.${token_key}" "$all_vars_temp")
        echo "  \"$token_key\": \"$token_value\"" >> "$TFVARS_FILE"
    done
    echo "}" >> "$TFVARS_FILE"
    
    # Cleanup
    rm -rf "$temp_dir"
    
    log_success "terraform.tfvars criado com configurações hierárquicas!"
    log_warning "LEMBRE-SE: terraform.tfvars está no .gitignore e NÃO deve ser commitado!"
}

# Função principal
main() {
    local action="${1:-load}"
    
    check_dependencies
    check_vault_password
    create_directory_structure
    
    case "$action" in
        "create")
            create_hierarchical_files
            ;;
        "edit")
            edit_file "$2"
            ;;
        "load"|"")
            load_hierarchical_secrets
            ;;
        *)
            log_error "Ação inválida: $action"
            echo "Uso: $0 [create|edit all|edit user|load]"
            exit 1
            ;;
    esac
}

main "$@"