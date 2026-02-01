#!/bin/bash

# Script para gerenciar VMs por usuário
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
ENVIRONMENT="${ENVIRONMENT:-dev}"
ENV_DIR="${PROJECT_DIR}/environments/${ENVIRONMENT}"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

show_help() {
    cat << EOF
Gerenciador de Infraestrutura Isolada por Usuário

USAGE:
    $0 <command> [options]

COMMANDS:
    init                    Inicializar Terraform
    plan                    Mostrar plano de execução
    apply                   Aplicar mudanças
    destroy                 Destruir infraestrutura
    
    list-vms               Listar todas as VMs
    list-users             Listar usuários e infraestrutura
    show-security          Mostrar matriz de segurança
    
    ssh-gateway <user>     Conectar ao gateway SSH do usuário
    ssh <vm-name>          Conectar via SSH (formato: user-vm)
    
    setup-vpn <user>       Configurar servidor VPN do usuário
    vpn-add-client <user> <client>  Adicionar cliente VPN
    
    logs <vm-name>         Mostrar logs do container
    status                 Status da infraestrutura

EXAMPLES:
    $0 apply
    $0 list-users
    $0 ssh-gateway rafael           # Conecta no bastion do Rafael
    $0 ssh rafael-control          # Conecta na VM control (via bastion)
    $0 setup-vpn rafael
    $0 vpn-add-client rafael laptop
    
ARQUITETURA:
    Cada usuário tem:
    - 1 SSH Gateway (único ponto SSH externo)  
    - 1 VPN Server (único ponto VPN externo)
    - N VMs internas (sem acesso direto externo)
    - Rede isolada (usuários não se veem)
EOF
}

terraform_init() {
    log "Inicializando Terraform..."
    terraform -chdir="$ENV_DIR" init
    success "Terraform inicializado"
}

terraform_plan() {
    log "Executando terraform plan..."
    terraform -chdir="$ENV_DIR" plan
}

terraform_apply() {
    log "Aplicando mudanças..."
    terraform -chdir="$ENV_DIR" apply -auto-approve
    success "Infraestrutura aplicada"
}

terraform_destroy() {
    warn "ATENÇÃO: Isso irá destruir toda a infraestrutura!"
    read -p "Tem certeza? (yes/no): " confirm
    if [ "$confirm" = "yes" ]; then
        terraform -chdir="$ENV_DIR" destroy
        success "Infraestrutura destruída"
    else
        log "Operação cancelada"
    fi
}

list_vms() {
    log "Listando VMs por tipo de acesso..."
    terraform -chdir="$ENV_DIR" output -json ansible_inventory | jq -r '
        "=== PONTOS DE ACESSO EXTERNO ===",
        "VM_NAME | USER | TYPE | IP_ADDRESS | SSH_PORT | PURPOSE",
        "---------|------|------|-----------|----------|--------",
        (.external_access.hosts[] as $host |
        ._meta.hostvars[$host] | 
        "\($host) | \(.user_group) | \(.service_type) | \(.ansible_host) | \(.ansible_port) | ACESSO EXTERNO"),
        "",
        "=== VMs INTERNAS (SEM ACESSO EXTERNO) ===",
        "VM_NAME | USER | TYPE | IP_ADDRESS | SSH_PORT | PURPOSE", 
        "---------|------|------|-----------|----------|--------",
        (.internal_vms.hosts[] as $host |
        ._meta.hostvars[$host] | 
        "\($host) | \(.user_group) | \(.service_type) | \(.ansible_host) | \(.ansible_port) | ISOLADA")
    ' | column -t -s '|'
}

list_users() {
    log "Infraestrutura por usuário..."
    terraform -chdir="$ENV_DIR" output -json user_infrastructure | jq -r '
        to_entries[] | 
        "╔══ Usuário: \(.key) (Rede: \(.value.network.subnet_cidr)) ══",
        "║",
        "║ 🌐 ACESSO EXTERNO:",
        "║   SSH Gateway: \(.value.external_access.ssh_gateway.hostname) (\(.value.external_access.ssh_gateway.ip):\(.value.external_access.ssh_gateway.ssh_port))",
        "║   VPN Server:  \(.value.external_access.vpn_server.hostname) (\(.value.external_access.vpn_server.ip):\(.value.external_access.vpn_server.vpn_port))",
        "║",
        "║ 🔒 VMs INTERNAS:", 
        (.value.internal_vms | to_entries[] | "║   \(.value.hostname): \(.value.ip):\(.value.ssh_port) (\(.value.purpose))"),
        "╚════════════════════════════════════════════",
        ""
    '
}

show_security() {
    log "Matriz de segurança..."
    terraform -chdir="$ENV_DIR" output -json security_summary | jq -r '
        "🔒 MODELO DE SEGURANÇA:",
        "  Nível: \(.isolation_level)",
        "  Pontos de acesso: \(.external_access_points)",
        "",
        "📋 ACESSO POR USUÁRIO:",
        (.access_matrix | to_entries[] | 
        "  Usuário: \(.key)",
        "    Internet → Usuário:",
        (.value.internet_to_user[] | "      - \(.)"),
        "    Dentro do usuário:",
        (.value.user_internal_access[] | "      - \(.)"),
        "    Isolamento: \(.value.isolation)",
        "")
    '
}

ssh_gateway() {
    local user="$1"
    if [ -z "$user" ]; then
        error "Usuário é obrigatório"
        exit 1
    fi
    
    local gateway_vm="${user}-ssh-gateway"
    local ssh_port=$(terraform -chdir="$ENV_DIR" output -json user_infrastructure | jq -r ".\"$user\".external_access.ssh_gateway.ssh_port // empty")
    
    if [ -z "$ssh_port" ]; then
        error "Gateway SSH para usuário '$user' não encontrado"
        exit 1
    fi
    
    log "Conectando no gateway SSH de $user (porta $ssh_port)..."
    ssh -o StrictHostKeyChecking=no -p "$ssh_port" ansible@localhost
}

setup_vpn() {
    local user="$1"
    if [ -z "$user" ]; then
        error "Usuário é obrigatório"
        exit 1
    fi
    
    log "Configurando VPN para usuário $user..."
    local vpn_vm="${user}-vpn-server"
    
    if ! docker ps | grep -q "$vpn_vm"; then
        error "Servidor VPN $vpn_vm não está rodando"
        exit 1
    fi
    
    log "Gerando chaves WireGuard..."
    docker exec "$vpn_vm" /opt/wireguard-manager.sh generate_keys
    success "VPN configurado para $user. Acesse via: docker exec -it $vpn_vm bash"
}

vpn_add_client() {
    local user="$1"
    local client_name="$2"
    
    if [ -z "$user" ] || [ -z "$client_name" ]; then
        error "Uso: vpn-add-client <user> <client-name>"
        exit 1
    fi
    
    local vpn_vm="${user}-vpn-server"
    
    if ! docker ps | grep -q "$vpn_vm"; then
        error "Servidor VPN $vpn_vm não está rodando"
        exit 1
    fi
    
    log "Adicionando cliente VPN: $client_name para usuário $user"
    docker exec "$vpn_vm" /opt/wireguard-manager.sh add_client "$client_name"
    success "Cliente $client_name adicionado. Config em $vpn_vm:/tmp/${client_name}.conf"
}

ssh_connect() {
    local vm_name="$1"
    if [ -z "$vm_name" ]; then
        error "Nome da VM é obrigatório (formato: user-vmname)"
        exit 1
    fi
    
    local ssh_port=$(terraform -chdir="$ENV_DIR" output -json vm_details | jq -r ".\"$vm_name\".ssh_port // empty")
    
    if [ -z "$ssh_port" ]; then
        error "VM '$vm_name' não encontrada"
        exit 1
    fi
    
    log "Conectando em $vm_name na porta $ssh_port..."
    ssh -o StrictHostKeyChecking=no -p "$ssh_port" ansible@localhost
}

show_logs() {
    local vm_name="$1"
    if [ -z "$vm_name" ]; then
        error "Nome da VM é obrigatório"
        exit 1
    fi
    
    log "Mostrando logs de $vm_name..."
    docker logs "$vm_name" 2>&1 | tail -50
}

show_status() {
    log "Status da infraestrutura isolada:"
    echo
    echo "🐳 CONTAINERS:"
    docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | head -1
    docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | grep -E "(rafael|usuario)" | sort
    echo
    list_users
}

add_vm() {
    local user="$1"
    local vm_name="$2"
    local ssh_port="$3"
    
    if [ -z "$user" ] || [ -z "$vm_name" ] || [ -z "$ssh_port" ]; then
        error "Uso: add-vm <user> <vm-name> <ssh-port>"
        exit 1
    fi
    
    warn "Para adicionar VM, edite terraform.tfvars manualmente:"
    echo "Adicione em users.$user.internal_vms:"
    echo "  $vm_name = { ssh_port = $ssh_port, cpus = 1, memory = \"1g\" }"
    echo "Depois execute: $0 apply"
}

# Parse command line
case "${1:-}" in
    init) terraform_init ;;
    plan) terraform_plan ;;
    apply) terraform_apply ;;
    destroy) terraform_destroy ;;
    list-vms) list_vms ;;
    list-users) list_users ;;
    show-security) show_security ;;
    ssh-gateway) ssh_gateway "$2" ;;
    ssh) ssh_connect "$2" ;;
    setup-vpn) setup_vpn "$2" ;;
    vpn-add-client) vpn_add_client "$2" "$3" ;;
    add-vm) add_vm "$2" "$3" "$4" ;;
    logs) show_logs "$2" ;;
    status) show_status ;;
    help|--help|-h) show_help ;;
    "") show_help ;;
    *) error "Comando desconhecido: $1"; show_help; exit 1 ;;
esac
