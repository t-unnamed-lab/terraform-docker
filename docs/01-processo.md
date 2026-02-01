# 1. Processo e testes locais

## 1.1 Resumo do fluxo
1. Terraform builda a imagem e cria rede/containers.
2. Cloud-init configura hostname, usuario e rede.
3. Ansible valida systemd e aplica tasks.

## 1.2 Requisitos
- Docker Engine/Docker Desktop
- Terraform 1.5+
- Python 3
- Ansible
- sshpass (opcional)

## 1.3 Provisionar (dev)
1. `cp environments/dev/terraform.tfvars.example environments/dev/terraform.tfvars`
2. (Opcional) `make secrets-create` e `make secrets-load`
3. `terraform -chdir=environments/dev init`
4. `terraform -chdir=environments/dev apply`

## 1.4 Verificacoes rapidas
- `docker ps`
- `docker exec -it dev-rafael-control systemctl is-system-running`
- `docker exec -it dev-rafael-control cloud-init status --wait`

## 1.5 Ansible
- `ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook -i ansible/inventory.py ansible/playbook.yml`
- Sucesso: `docker exec -it dev-rafael-control ls -l /tmp/hello-from-ansible`

## 1.6 Limpeza
- `terraform -chdir=environments/dev destroy -auto-approve`

## 1.7 Notas (macOS/Windows)
- IPs 192.168.x.x nao sao roteaveis do host.
- O inventory usa ProxyJump via `control` quando necessario.
