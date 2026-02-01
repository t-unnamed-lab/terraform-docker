#!/bin/bash
# =============================================================================
# INFRASTRUCTURE LAYERS MANAGEMENT SCRIPT
# =============================================================================
# 
# Este script gerencia a criação de infraestrutura em camadas:
# - SHARED: Recursos compartilhados entre todos os usuários
# - USER: Recursos isolados por usuário
#
# Cada camada pode ter segmentos:
# - infra: Rede e recursos de infraestrutura
# - application: Rede e recursos de aplicação
#
# =============================================================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
ENVIRONMENT="${ENVIRONMENT:-dev}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "\n${PURPLE}=== $1 ===${NC}"
}

# Available layers and segments
LAYERS=("shared" "user")
SEGMENTS=("infra" "application")

# Docker stack names
SHARED_STACK="shared-lab"

usage() {
    cat << EOF
Usage: $0 [COMMAND] [OPTIONS]

COMMANDS:
    list                    List available layers and segments
    deploy LAYER [SEGMENT]  Deploy infrastructure layer/segment
    destroy LAYER [SEGMENT] Destroy infrastructure layer/segment
    status                  Show current infrastructure status
    stacks                  Manage Docker stacks

LAYERS:
    shared                  Shared infrastructure (all users)
    user USER_NAME          User-specific infrastructure

SEGMENTS:
    infra                   Infrastructure network segment
    application             Application network segment

EXAMPLES:
    $0 deploy shared infra              # Deploy shared infrastructure
    $0 deploy shared application        # Deploy shared applications
    $0 deploy user rafael infra         # Deploy user rafael infrastructure
    $0 deploy user rafael application   # Deploy user rafael applications
    $0 destroy shared                   # Destroy all shared resources
    $0 status                           # Show current status
    $0 stacks list                      # List Docker stacks

EOF
}

list_infrastructure() {
    print_header "Available Infrastructure Layers"
    
    echo -e "${CYAN}SHARED LAYER:${NC}"
    echo "  - shared_infra      (Shared infrastructure network)"
    echo "  - shared_application (Shared application network)"
    
    echo -e "\n${CYAN}USER LAYERS:${NC}"
    echo "  - user_<name>_infra        (User infrastructure network)"
    echo "  - user_<name>_application  (User application network)"
    
    echo -e "\n${CYAN}DOCKER STACKS:${NC}"
    echo "  - shared-lab        (Shared resources stack)"
    echo "  - user-<name>       (User-specific stack)"
}

get_user_stack_name() {
    local user_name="$1"
    echo "user-${user_name}"
}

deploy_layer() {
    local layer="$1"
    local segment="$2"
    local user_name="$3"
    
    print_header "Deploying Infrastructure Layer"
    
    case "$layer" in
        "shared")
            if [[ -z "$segment" ]]; then
                deploy_shared_all
            else
                deploy_shared_segment "$segment"
            fi
            ;;
        "user")
            if [[ -z "$user_name" ]]; then
                print_error "User name required for user layer"
                exit 1
            fi
            if [[ -z "$segment" ]]; then
                deploy_user_all "$user_name"
            else
                deploy_user_segment "$user_name" "$segment"
            fi
            ;;
        *)
            print_error "Unknown layer: $layer"
            usage
            exit 1
            ;;
    esac
}

deploy_shared_all() {
    print_status "Deploying all shared infrastructure..."
    deploy_shared_segment "infra"
    deploy_shared_segment "application"
}

deploy_shared_segment() {
    local segment="$1"
    print_status "Deploying shared $segment segment..."
    
    # Generate docker-compose for shared segment
    generate_shared_compose "$segment"
    
    # Deploy using Docker Stack
    docker stack deploy -c "docker-compose.shared-${segment}.yml" "${SHARED_STACK}-${segment}"
    
    print_success "Shared $segment segment deployed successfully"
}

deploy_user_all() {
    local user_name="$1"
    print_status "Deploying all infrastructure for user: $user_name"
    deploy_user_segment "$user_name" "infra"
    deploy_user_segment "$user_name" "application"
}

deploy_user_segment() {
    local user_name="$1"
    local segment="$2"
    local stack_name=$(get_user_stack_name "$user_name")
    
    print_status "Deploying user $user_name $segment segment..."
    
    # Generate docker-compose for user segment
    generate_user_compose "$user_name" "$segment"
    
    # Deploy using Docker Stack
    docker stack deploy -c "docker-compose.user-${user_name}-${segment}.yml" "${stack_name}-${segment}"
    
    print_success "User $user_name $segment segment deployed successfully"
}

generate_shared_compose() {
    local segment="$1"
    local compose_file="docker-compose.shared-${segment}.yml"
    
    print_status "Generating shared $segment compose file: $compose_file"
    
    # Calculate subnet based on segment
    local subnet_id
    local gateway_ip
    local service_ip
    
    if [[ "$segment" == "infra" ]]; then
        subnet_id="1"
        gateway_ip="172.20.1.1"
        service_ip="172.20.1.10"
    else
        subnet_id="2" 
        gateway_ip="172.20.2.1"
        service_ip="172.20.2.10"
    fi
    
    cat > "$compose_file" << EOF
version: '3.8'

networks:
  shared_${segment}:
    driver: overlay
    ipam:
      driver: default
      config:
        - subnet: 172.20.${subnet_id}.0/24

services:
  shared-${segment}-gateway:
    image: vm-sim:latest
    hostname: shared-${segment}-gateway
    cap_add:
      - SYS_ADMIN
    networks:
      shared_${segment}:
        ipv4_address: ${service_ip}
    deploy:
      replicas: 1
      placement:
        constraints:
          - node.role == manager
    labels:
      - "layer=shared"
      - "segment=${segment}"
      - "type=gateway"

  shared-${segment}-vm1:
    image: vm-sim:latest
    hostname: shared-${segment}-vm1
    cap_add:
      - SYS_ADMIN
    networks:
      shared_${segment}:
        ipv4_address: 172.20.${subnet_id}.20
    deploy:
      replicas: 1
      placement:
        constraints:
          - node.role == manager
    labels:
      - "layer=shared"
      - "segment=${segment}"
      - "type=vm"

EOF

    print_success "Generated $compose_file"
}

generate_user_compose() {
    local user_name="$1"
    local segment="$2"
    local compose_file="docker-compose.user-${user_name}-${segment}.yml"
    
    print_status "Generating user $user_name $segment compose file: $compose_file"
    
    # Calculate subnet: 192.168.USER_ID.0/24
    # For simplicity, user rafael = ID 10, alice = ID 20, etc.
    local user_id
    case "$user_name" in
        "rafael") user_id=10 ;;
        "alice") user_id=20 ;;
        "bob") user_id=30 ;;
        *) user_id=99 ;;
    esac
    
    # Segment offset: infra = 0, application = 100
    local segment_offset
    case "$segment" in
        "infra") segment_offset=0 ;;
        "application") segment_offset=100 ;;
    esac
    
    local subnet_third=$((user_id + segment_offset))
    
    cat > "$compose_file" << EOF
version: '3.8'

networks:
  user_${user_name}_${segment}:
    driver: overlay
    ipam:
      driver: default
      config:
        - subnet: 192.168.${subnet_third}.0/24

services:
  ${user_name}-${segment}-control:
    image: vm-sim:latest
    hostname: ${user_name}-${segment}-control
    cap_add:
      - SYS_ADMIN
    networks:
      user_${user_name}_${segment}:
        ipv4_address: 192.168.${subnet_third}.10
    volumes:
      - ${user_name}-${segment}-data:/data
    deploy:
      replicas: 1
      placement:
        constraints:
          - node.role == manager
    labels:
      - "layer=user"
      - "user=${user_name}"
      - "segment=${segment}"
      - "type=control"

  ${user_name}-${segment}-vm1:
    image: vm-sim:latest
    hostname: ${user_name}-${segment}-vm1
    cap_add:
      - SYS_ADMIN
    networks:
      user_${user_name}_${segment}:
        ipv4_address: 192.168.${subnet_third}.20
    volumes:
      - ${user_name}-${segment}-vm1:/data
    deploy:
      replicas: 1
      placement:
        constraints:
          - node.role == manager
    labels:
      - "layer=user"
      - "user=${user_name}"
      - "segment=${segment}"
      - "type=vm"

  ${user_name}-${segment}-vm2:
    image: vm-sim:latest
    hostname: ${user_name}-${segment}-vm2
    cap_add:
      - SYS_ADMIN
    networks:
      user_${user_name}_${segment}:
        ipv4_address: 192.168.${subnet_third}.21
    volumes:
      - ${user_name}-${segment}-vm2:/data
    deploy:
      replicas: 1
      placement:
        constraints:
          - node.role == manager
    labels:
      - "layer=user"
      - "user=${user_name}"
      - "segment=${segment}"
      - "type=vm"

volumes:
  ${user_name}-${segment}-data:
    driver: local
  ${user_name}-${segment}-vm1:
    driver: local
  ${user_name}-${segment}-vm2:
    driver: local

EOF

    print_success "Generated $compose_file"
}

destroy_layer() {
    local layer="$1"
    local segment="$2"
    local user_name="$3"
    
    print_header "Destroying Infrastructure Layer"
    
    case "$layer" in
        "shared")
            if [[ -z "$segment" ]]; then
                destroy_shared_all
            else
                destroy_shared_segment "$segment"
            fi
            ;;
        "user")
            if [[ -z "$user_name" ]]; then
                print_error "User name required for user layer"
                exit 1
            fi
            if [[ -z "$segment" ]]; then
                destroy_user_all "$user_name"
            else
                destroy_user_segment "$user_name" "$segment"
            fi
            ;;
        *)
            print_error "Unknown layer: $layer"
            usage
            exit 1
            ;;
    esac
}

destroy_shared_all() {
    print_status "Destroying all shared infrastructure..."
    destroy_shared_segment "infra"
    destroy_shared_segment "application"
}

destroy_shared_segment() {
    local segment="$1"
    print_status "Destroying shared $segment segment..."
    
    docker stack rm "${SHARED_STACK}-${segment}" 2>/dev/null || true
    
    # Wait for stack to be removed
    sleep 5
    
    # Clean up compose file
    rm -f "docker-compose.shared-${segment}.yml"
    
    print_success "Shared $segment segment destroyed"
}

destroy_user_all() {
    local user_name="$1"
    print_status "Destroying all infrastructure for user: $user_name"
    destroy_user_segment "$user_name" "infra"
    destroy_user_segment "$user_name" "application"
}

destroy_user_segment() {
    local user_name="$1"
    local segment="$2"
    local stack_name=$(get_user_stack_name "$user_name")
    
    print_status "Destroying user $user_name $segment segment..."
    
    docker stack rm "${stack_name}-${segment}" 2>/dev/null || true
    
    # Wait for stack to be removed
    sleep 5
    
    # Clean up compose file
    rm -f "docker-compose.user-${user_name}-${segment}.yml"
    
    print_success "User $user_name $segment segment destroyed"
}

show_status() {
    print_header "Infrastructure Status"
    
    print_status "Docker Stacks:"
    if docker stack ls --format "table {{.Name}}\t{{.Services}}" | grep -E "(shared-lab|user-)" > /dev/null 2>&1; then
        docker stack ls --format "table {{.Name}}\t{{.Services}}" | grep -E "(shared-lab|user-)"
    else
        echo "  No infrastructure stacks running"
    fi
    
    print_status "Docker Networks:"
    if docker network ls --filter "name=shared_" --filter "name=user_" --format "table {{.Name}}\t{{.Driver}}\t{{.Scope}}" | tail -n +2 | head -20; then
        docker network ls --filter "name=shared_" --filter "name=user_" --format "table {{.Name}}\t{{.Driver}}\t{{.Scope}}" | tail -n +2 | head -20
    else
        echo "  No infrastructure networks found"
    fi
}

manage_stacks() {
    local action="$1"
    
    case "$action" in
        "list")
            print_header "Docker Stacks"
            docker stack ls
            ;;
        "services")
            print_header "Stack Services"
            for stack in $(docker stack ls --format "{{.Name}}" | grep -E "(shared-lab|user-)"); do
                print_status "Services in stack: $stack"
                docker stack services "$stack" --format "table {{.Name}}\t{{.Replicas}}\t{{.Image}}"
                echo
            done
            ;;
        *)
            print_error "Unknown stacks command: $action"
            echo "Available: list, services"
            ;;
    esac
}

# Main command handling
case "${1:-}" in
    "list")
        list_infrastructure
        ;;
    "deploy")
        if [[ "$2" == "user" ]]; then
            deploy_layer "$2" "$4" "$3"  # layer, segment, user_name
        else
            deploy_layer "$2" "$3"       # layer, segment
        fi
        ;;
    "destroy")
        if [[ "$2" == "user" ]]; then
            destroy_layer "$2" "$4" "$3" # layer, segment, user_name
        else
            destroy_layer "$2" "$3"      # layer, segment
        fi
        ;;
    "status")
        show_status
        ;;
    "stacks")
        manage_stacks "$2"
        ;;
    "help"|"-h"|"--help")
        usage
        ;;
    *)
        echo "Invalid command: ${1:-}"
        usage
        exit 1
        ;;
esac