# Terraform + Docker VM Lab

## 1. Objetivo
Simular VMs com containers Docker (systemd + cloud-init), provisionadas por Terraform e configuradas por Ansible.

## 2. Requisitos
- Docker Engine/Docker Desktop
- Terraform 1.5+
- Python 3
- Ansible
- sshpass (opcional para login por senha)

## 3. Estrutura principal
- `environments/dev` (root module)
- `modules/vm-infrastructure` (module)
- `docker/Dockerfile.vm` (imagem base)
- `cloud-init/templates` (cloud-init)
- `ansible/inventory.py` e `ansible/playbook.yml`
- `docs/`

## 4. Quick start (dev)
1. Copie o tfvars:
   - `cp environments/dev/terraform.tfvars.example environments/dev/terraform.tfvars`
2. (Opcional) Secrets:
   - `make secrets-create`
   - `make secrets-load`
3. Terraform:
   - `terraform -chdir=environments/dev init`
   - `terraform -chdir=environments/dev apply`
4. Ansible:
   - `ANSIBLE_HOST_KEY_CHECKING=False ansible-playbook -i ansible/inventory.py ansible/playbook.yml`

## 5. Verificacoes rapidas
- `docker ps`
- `docker exec -it dev-rafael-control systemctl is-system-running`
- `docker exec -it dev-rafael-control cloud-init status --wait`
- `docker exec -it dev-rafael-control ls -l /tmp/hello-from-ansible`

## 6. Documentacao
1. `docs/01-processo.md`
2. `docs/02-secrets.md`
3. `docs/03-arquitetura-camadas.md`
4. `docs/04-exemplo-usuario.md`

## 7. Autor
Rafael Friederick
GitHub: https://github.com/rafaelmfried
