# 2. Arquitetura em camadas (opcional)

## 2.1 Quando usar
Para segmentar recursos em camadas compartilhadas (shared) e por usuario (user).

## 2.2 Ativar
1. Em `environments/<env>/terraform.tfvars`:
   - `enable_layers = true`
2. Executar:
   - `make layer-migrate`
   - `make layer-deploy-shared`
   - `make layer-deploy-user USER=rafael`

## 2.3 Comandos essenciais
- Status: `make layer-status`
- Deploy shared: `make layer-deploy-shared`
- Deploy user: `make layer-deploy-user USER=rafael`
- Destroy user: `make layer-destroy-user USER=rafael`
- Destroy shared: `make layer-destroy-shared`

## 2.4 Debug rapido
- `docker stack ls`
- `docker stack ps shared-lab --no-trunc`
- `docker stack ps user-rafael --no-trunc`
- `docker network ls | grep user_`
