# 4. Exemplo de usuario (modo tradicional)

## 4.1 Exemplo no tfvars
Arquivo: `environments/dev/terraform.tfvars`

```hcl
users = {
  rafael = {
    subnet_cidr = "192.168.10.0/24"
    gateway     = "192.168.10.1"

    external_access = {
      control    = { ssh_port = 2221, cpus = 2, memory = "2g" }
      vpn_server = { ssh_port = 2222, vpn_port = 51820, cpus = 1, memory = "1g" }
    }

    internal_vms = {
      firewall = { cpus = 1, memory = "1g" }
      vm1      = { cpus = 1, memory = "1g" }
      vm2      = { cpus = 1, memory = "1g" }
    }
  }
}
```

## 4.2 Acesso
- Externo:
  - `ssh -p 2221 ansible@localhost` (control)
  - `ssh -p 2222 ansible@localhost` (vpn_server)
- Interno:
  - via ProxyJump pelo `control` (inventory ja faz)

## 4.3 Notas
- IPs internos: firewall .5, vpn .6, control .10, internos .20+.
- Para camadas, veja `docs/03-arquitetura-camadas.md`.
