# Terraform + Docker + Cloud-Init Lab

Simula um ambiente tipo Proxmox usando containers com systemd, cloud-init e provisionamento via Terraform + Ansible.

## Prerequisitos

- Docker Engine/Docker Desktop
- Terraform 1.5+
- Ansible
- Python 3

## Como usar (resumo)

1. `cp terraform.tfvars.example terraform.tfvars`
2. `terraform init`
3. `terraform apply`
4. `ansible-playbook -i ansible/inventory.py ansible/playbook.yml`

## Documentacao

- `docs/PROCESS.md`

## Autor

Author: Rafael Friederick  
GitHub: [github.com/rafaelmfried](https://github.com/rafaelmfried)
