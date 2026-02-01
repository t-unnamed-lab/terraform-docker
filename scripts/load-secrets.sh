#!/bin/bash
# =============================================================================
# SCRIPT DE GERENCIAMENTO DE SECRETS - Ansible Vault + Terraform
# =============================================================================
# 
# Este script facilita o gerenciamento de secrets criptografados com 
# ansible-vault e sua integração com Terraform.
#
# Uso:
#   ./scripts/load-secrets.sh           # Carregar secrets para o Terraform
#   ./scripts/load-secrets.sh create    # Criar novo arquivo de secrets
#   ./scripts/load-secrets.sh edit      # Editar secrets existentes
#   ./scripts/load-secrets.sh rotate    # Rotacionar vault password
#   ./scripts/load-secrets.sh validate  # Validar arquivo de secrets
#
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
SECRETS_DIR="$PROJECT_DIR/secrets"
ENVIRONMENT=${ENVIRONMENT:-dev}
SECRETS_FILE="$SECRETS_DIR/environments/$ENVIRONMENT/secrets.yml"
ENV_DIR="${PROJECT_DIR}/environments/${ENVIRONMENT}"
TFVARS_FILE="$ENV_DIR/terraform.tfvars"
VAULT_PASS_FILE="$SECRETS_DIR/.vault_pass"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Funções de log
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Verificar se ansible-vault está disponível
check_ansible_vault() {
    if ! command -v ansible-vault &> /dev/null; then
        log_error "ansible-vault não encontrado! Instale o Ansible:"
        echo "  brew install ansible"
        echo "  # ou"
        echo "  pip install ansible"
        exit 1
    fi
}

# Verificar se yq está disponível (para parsing YAML)
check_yq() {
    if ! command -v yq &> /dev/null; then
        log_warning "yq não encontrado! Tentando instalar..."
        if command -v brew &> /dev/null; then
            brew install yq
        else
            log_error "Instale yq manualmente: https://github.com/mikefarah/yq"
            exit 1
        fi
    fi
}

# Carregar secrets do vault para terraform.tfvars
load_secrets() {
    log_info "Carregando secrets do ansible-vault para terraform.tfvars..."
    
    if [[ ! -f "$SECRETS_FILE" ]]; then
        log_error "Arquivo secrets.yml não encontrado!"
        log_info "Crie um novo com: make secrets-create"
        exit 1
    fi
    
    # Backup do tfvars atual
    if [[ -f "$TFVARS_FILE" ]]; then
        cp "$TFVARS_FILE" "${TFVARS_FILE}.backup.$(date +%Y%m%d_%H%M%S)"
    fi
    
    # Descriptografar e extrair variáveis
    local decrypted=$(ansible-vault decrypt "$SECRETS_FILE" --vault-password-file="$VAULT_PASS_FILE" --output=-)
    
    # Extrair variáveis sensíveis
    local ssh_keys=$(echo "$decrypted" | yq '.ssh_authorized_keys')
    local ansible_password=$(echo "$decrypted" | yq '.default_ansible_password')
    local wg_private_key=$(echo "$decrypted" | yq '.wireguard_private_key // "secret_key_placeholder"')
    local wg_public_key=$(echo "$decrypted" | yq '.wireguard_public_key // "public_key_placeholder"')
    local wg_keys=$(echo "$decrypted" | yq '.wireguard_keys // {}')
    local user_passwords=$(echo "$decrypted" | yq '.user_passwords // {}')
    
    # Adicionar seção de secrets ao tfvars
    cat >> "$TFVARS_FILE" << EOF

# SECRETS (carregados automaticamente do secrets.yml)
# As seguintes variáveis são carregadas do arquivo secrets.yml criptografado
# ATENÇÃO: Este arquivo foi gerado automaticamente pelo script load-secrets.sh
# Não edite esta seção manualmente!

cloud_init_ssh_authorized_keys = $ssh_keys

default_ansible_password = "$ansible_password"

wireguard_private_key = "$wg_private_key"

wireguard_public_key = "$wg_public_key"

wireguard_keys = $wg_keys

user_passwords = $user_passwords
EOF
    
    log_success "Secrets carregados com sucesso!"
}

# Criar novo arquivo de secrets
create_secrets() {
    log_info "Criando novo arquivo de secrets..."
    
    if [[ -f "$SECRETS_FILE" ]]; then
        read -p "Arquivo secrets.yml já existe. Sobrescrever? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_info "Operação cancelada."
            exit 0
        fi
    fi
    
    # Verificar se existe exemplo
    if [[ -f "$SECRETS_DIR/templates/secrets.yml.example" ]]; then
        log_info "Usando template do secrets.yml.example..."
        mkdir -p "$(dirname "$SECRETS_FILE")"
        ansible-vault create "$SECRETS_FILE" --vault-password-file="$VAULT_PASS_FILE" < "$SECRETS_DIR/templates/secrets.yml.example"
    else
        mkdir -p "$(dirname "$SECRETS_FILE")"
        ansible-vault create "$SECRETS_FILE" --vault-password-file="$VAULT_PASS_FILE"
    fi
    
    log_success "Arquivo de secrets criado com sucesso!"
    log_info "Para editar: $0 edit"
}

# Editar arquivo de secrets
edit_secrets() {
    log_info "Editando arquivo de secrets..."
    
    if [[ ! -f "$SECRETS_FILE" ]]; then
        log_error "Arquivo secrets.yml não encontrado!"
        log_info "Crie um novo com: $0 create"
        exit 1
    fi
    
    ansible-vault edit "$SECRETS_FILE" --vault-password-file="$VAULT_PASS_FILE"
    log_success "Arquivo de secrets editado com sucesso!"
}

# Validar arquivo de secrets
validate_secrets() {
    log_info "Validando arquivo de secrets..."
    
    if [[ ! -f "$SECRETS_FILE" ]]; then
        log_error "Arquivo secrets.yml não encontrado!"
        exit 1
    fi
    
    # Verificar se o arquivo pode ser decriptado
    if ansible-vault view "$SECRETS_FILE" --vault-password-file="$VAULT_PASS_FILE" >/dev/null 2>&1; then
        log_success "Arquivo de secrets válido!"
        
        # Verificar campos obrigatórios
        log_info "Verificando campos obrigatórios..."
        local decrypted_content
        decrypted_content=$(ansible-vault view "$SECRETS_FILE" --vault-password-file="$VAULT_PASS_FILE" 2>/dev/null)
        
        local required_fields=("ssh_authorized_keys" "default_ansible_password")
        local missing_fields=()
        
        for field in "${required_fields[@]}"; do
            if ! echo "$decrypted_content" | yq eval ".${field}" - >/dev/null 2>&1; then
                missing_fields+=("$field")
            fi
        done
        
        if [[ ${#missing_fields[@]} -gt 0 ]]; then
            log_warning "Campos obrigatórios ausentes:"
            printf '%s\n' "${missing_fields[@]}"
        else
            log_success "Todos os campos obrigatórios presentes!"
        fi
    else
        log_error "Falha ao validar arquivo de secrets!"
        exit 1
    fi
}

# Extrair valores do arquivo de secrets e criar terraform.tfvars
load_secrets_to_terraform() {
    log_info "Carregando secrets para terraform.tfvars..."
    
    if [[ ! -f "$SECRETS_FILE" ]]; then
        log_error "Arquivo secrets.yml não encontrado!"
        log_info "Crie um novo com: $0 create"
        exit 1
    fi
    
    # Verificar se terraform.tfvars.example existe como base
    if [[ ! -f "$ENV_DIR/terraform.tfvars.example" ]]; then
        log_error "terraform.tfvars.example não encontrado em $ENV_DIR!"
        exit 1
    fi
    
    # Backup do terraform.tfvars existente
    if [[ -f "$TFVARS_FILE" ]]; then
        mkdir -p "$SECRETS_DIR/backups"
        cp "$TFVARS_FILE" "$SECRETS_DIR/backups/terraform.tfvars.backup.$(date +%s)"
        log_info "Backup criado: $SECRETS_DIR/backups/terraform.tfvars.backup.$(date +%s)"
    fi
    
    log_info "Decriptando secrets..."
    local decrypted_content
    decrypted_content=$(ansible-vault view "$SECRETS_FILE" 2>/dev/null)
    
    # Extrair chaves SSH
    local ssh_keys
    ssh_keys=$(echo "$decrypted_content" | yq eval '.ssh_authorized_keys | @json' - 2>/dev/null || echo '[]')
    
    # Extrair senha padrão do ansible
    local ansible_password
    ansible_password=$(echo "$decrypted_content" | yq eval '.default_ansible_password' - 2>/dev/null || echo '"ansible"')
    
    # Extrair chaves WireGuard globais
    local wg_private_key
    wg_private_key=$(echo "$decrypted_content" | yq eval '.wireguard_private_key // "secret_key_placeholder"' - 2>/dev/null)
    
    local wg_public_key  
    wg_public_key=$(echo "$decrypted_content" | yq eval '.wireguard_public_key // "public_key_placeholder"' - 2>/dev/null)
    
    # Extrair chaves WireGuard por usuário
    local wg_keys
    wg_keys=$(echo "$decrypted_content" | yq eval '.wireguard_keys // {}' -o=json - 2>/dev/null || echo '{}')
    
    # Extrair senhas por usuário  
    local user_passwords
    user_passwords=$(echo "$decrypted_content" | yq eval '.user_passwords // {}' -o=json - 2>/dev/null || echo '{}')
    
    # Garantir que a senha tem aspas
    if [[ ! "$ansible_password" =~ ^\".*\"$ ]]; then
        ansible_password="\"$ansible_password\""
    fi
    
    if [[ ! "$wg_private_key" =~ ^\".*\"$ ]]; then
        wg_private_key="\"$wg_private_key\""
    fi
    
    if [[ ! "$wg_public_key" =~ ^\".*\"$ ]]; then
        wg_public_key="\"$wg_public_key\""
    fi
    
    # Criar terraform.tfvars baseado no exemplo
    log_info "Criando terraform.tfvars..."
    cp "$ENV_DIR/terraform.tfvars.example" "$TFVARS_FILE"
    
    # Adicionar secrets ao final do arquivo
    cat >> "$TFVARS_FILE" << EOF

# =============================================================================
# SECRETS (carregados automaticamente do secrets.yml)
# =============================================================================
# ATENÇÃO: Este arquivo foi gerado automaticamente pelo script load-secrets.sh
# NÃO edite as variáveis abaixo manualmente!

cloud_init_ssh_authorized_keys = $ssh_keys

default_ansible_password = $ansible_password

wireguard_private_key = $wg_private_key

wireguard_public_key = $wg_public_key

wireguard_keys = $wg_keys

user_passwords = $user_passwords

EOF
    
    log_success "terraform.tfvars criado com secrets carregados!"
    log_warning "LEMBRE-SE: terraform.tfvars está no .gitignore e NÃO deve ser commitado!"
}

# Rotacionar senha do vault
rotate_vault_password() {
    log_info "Rotacionando senha do vault..."
    
    if [[ ! -f "$SECRETS_FILE" ]]; then
        log_error "Arquivo secrets.yml não encontrado!"
        exit 1
    fi
    
    ansible-vault rekey "$SECRETS_FILE" --vault-password-file="$VAULT_PASS_FILE"
    log_success "Senha do vault rotacionada com sucesso!"
}

# Gerar chaves WireGuard
generate_wireguard_keys() {
    log_info "Gerando chaves WireGuard..."
    
    if ! command -v wg &> /dev/null; then
        log_error "WireGuard (wg) não encontrado! Instale:"
        echo "  brew install wireguard-tools"
        echo "  # ou"
        echo "  apt install wireguard-tools"
        exit 1
    fi
    
    local private_key
    local public_key
    private_key=$(wg genkey)
    public_key=$(echo "$private_key" | wg pubkey)
    
    echo "Chaves WireGuard geradas:"
    echo "Private Key: $private_key"
    echo "Public Key:  $public_key"
    echo ""
    echo "Adicione estas chaves ao seu secrets.yml:"
    echo "wireguard_keys:"
    echo "  seu_usuario:"
    echo "    private_key: \"$private_key\""
    echo "    public_key: \"$public_key\""
}

# Exibir ajuda
show_help() {
    cat << EOF
SCRIPT DE GERENCIAMENTO DE SECRETS - Ansible Vault + Terraform

USO:
    $0 [COMANDO]

COMANDOS:
    (sem comando)     Carregar secrets para terraform.tfvars
    create           Criar novo arquivo de secrets criptografado
    edit             Editar arquivo de secrets existente
    validate         Validar arquivo de secrets
    rotate           Rotacionar senha do vault
    genkeys          Gerar chaves WireGuard
    help             Mostrar esta ajuda

EXEMPLOS:
    $0               # Carrega secrets para Terraform
    $0 create        # Cria secrets.yml criptografado
    $0 edit          # Edita secrets existentes
    $0 validate      # Valida arquivo de secrets

ARQUIVOS:
    secrets.yml                - Secrets criptografados (ansible-vault)
    secrets.yml.example        - Template para secrets
    terraform.tfvars           - Variáveis Terraform (gerado automaticamente)
    terraform.tfvars.example   - Template para terraform.tfvars

EOF
}

# Verificar dependências
main() {
    check_ansible_vault
    check_yq
    
    case "${1:-load}" in
        "create")
            create_secrets
            ;;
        "edit")
            edit_secrets
            ;;
        "validate")
            validate_secrets
            ;;
        "rotate")
            rotate_vault_password
            ;;
        "genkeys")
            generate_wireguard_keys
            ;;
        "load"|"")
            load_secrets_to_terraform
            ;;
        "help"|"-h"|"--help")
            show_help
            ;;
        *)
            log_error "Comando desconhecido: $1"
            echo ""
            show_help
            exit 1
            ;;
    esac
}

main "$@"