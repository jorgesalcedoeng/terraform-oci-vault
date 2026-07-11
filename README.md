# 🔐 OCI Vault Lab — Secrets con Rotación Automática

Lab de **OCI Vault + Secrets Management** con **rotación automática cada 30 días** implementada vía OCI Functions. Toda la infraestructura desplegada con Terraform.

## Qué incluye

| Componente | Propósito |
|---|---|
| **Vault** | Contenedor de llaves y secrets (equivalente a KMS + Secrets Manager de AWS combinados) |
| **Master Encryption Key** | Llave AES-256 que cifra los secrets |
| **2 Secrets** | `app-password` (32 chars) y `api-token` (48 hex) |
| **Rotator Function** | Python que genera nuevos valores y publica nueva versión |
| **Rotation Config** | Cada secret tiene `rotation_config` que dispara la Function cada 30 días |
| **Dynamic Group + Policies** | IAM para que la Function acceda a los secrets |

## Arquitectura

```
                 ┌─────────────────────────┐
                 │      OCI Vault          │
                 │  ┌───────────────────┐  │
                 │  │ Master Key (AES)  │  │
                 │  └───────────────────┘  │
                 │  ┌───────────────────┐  │
                 │  │ Secret 1: pwd     │──┼──rotation_config──┐
                 │  │  version 5 (curr) │  │  P30D (cada 30d)  │
                 │  └───────────────────┘  │                   │
                 │  ┌───────────────────┐  │                   │
                 │  │ Secret 2: token   │──┼──rotation_config──┤
                 │  │  version 3 (curr) │  │                   │
                 │  └───────────────────┘  │                   │
                 └─────────────────────────┘                   │
                                                                ▼
                                            ┌──────────────────────┐
                                            │  Rotator Function    │
                                            │  (Python + fdk)      │
                                            │                      │
                                            │  Resource Principal  │
                                            │  → read secret       │
                                            │  → generate new val  │
                                            │  → publish version   │
                                            └──────────────────────┘
```

**Flujo de rotación automática**:

1. Vault detecta que un secret cumplió su `rotation_interval` (30 días)
2. Vault invoca la Function pasando `{"secretId": "ocid1..."}`
3. Function autentica con Resource Principal
4. Function lee la `metadata` del secret (tipo, longitud)
5. Function genera un nuevo valor random
6. Function publica una nueva versión con `update_secret`
7. El nuevo valor pasa a ser la versión CURRENT

## Requisitos

- Terraform `>= 1.5`
- OCI CLI configurado (`~/.oci/config` con profile `DEFAULT`)
- Docker corriendo localmente
- Auth Token de OCI (Consola → tu perfil → **Auth Tokens** → **Generate**)

## Despliegue en 5 fases

Como en el lab de Functions, necesitamos fases porque la Function necesita la imagen en OCIR antes de crearse.

### 1. Configurar variables

Edita `terraform.tfvars`:

```hcl
compartment_ocid = "ocid1.compartment.oc1..xxxx"
project_name     = "vault-lab"
vault_type       = "DEFAULT"   # o VIRTUAL_PRIVATE (~$1000/mes)

rotation_function_image_url = "REEMPLAZAR_DESPUES_DEL_DOCKER_PUSH"
rotation_period_days        = 30
```

### 2. Crear repo OCIR primero

```bash
terraform init
terraform apply -target=module.rotation.oci_artifacts_container_repository.rotator_repo -auto-approve
```

### 3. Crear infra base (network, vault, IAM)

```bash
terraform apply \
  -target=module.network \
  -target=module.vault \
  -target=module.iam \
  -auto-approve
```

⏱️ ~3 minutos.

### 4. Build y push de la Function

```bash
./build-and-push.sh
```

Al terminar imprime la URL para tu `terraform.tfvars`.

### 5. Deploy final

Copia la URL en `terraform.tfvars`:

```hcl
rotation_function_image_url = "iad.ocir.io/<tu-namespace>/vault-lab/secret-rotator:1.0.0"
```

Y aplica:

```bash
terraform apply -auto-approve
```

⏱️ ~2 minutos. Se crean Function + Application + Secrets con rotación config.

## Validación

```bash
# 1. Ver el valor actual del app-password
SECRET_ID=$(terraform output -raw secret_app_password_id)

oci secrets secret-bundle get \
  --secret-id $SECRET_ID \
  --query 'data."secret-bundle-content".content' \
  --raw-output | base64 -d
# Debería mostrar el password de 32 chars

# 2. Ver la versión actual
oci vault secret get \
  --secret-id $SECRET_ID \
  --query 'data."current-version-number"'
# Muestra 1 (versión inicial)

# 3. Rotar manualmente (sin esperar 30 días)
FN_ID=$(terraform output -raw rotator_function_id)

oci fn function invoke \
  --function-id $FN_ID \
  --file /tmp/rotation-result.json \
  --body "{\"secret_id\":\"$SECRET_ID\"}"

cat /tmp/rotation-result.json
# Deberías ver {"status":"success","new_version":2,...}

# 4. Verificar que la versión aumentó
oci vault secret get \
  --secret-id $SECRET_ID \
  --query 'data."current-version-number"'
# Ahora muestra 2

# 5. Ver el nuevo valor
oci secrets secret-bundle get \
  --secret-id $SECRET_ID \
  --query 'data."secret-bundle-content".content' \
  --raw-output | base64 -d
# Debería mostrar un password DIFERENTE al anterior
```

## Consumir el secret desde código

**Python (dentro de OCI, con Resource Principal):**

```python
import base64
import oci

signer = oci.auth.signers.get_resource_principals_signer()
client = oci.secrets.SecretsClient(config={}, signer=signer)

bundle = client.get_secret_bundle(secret_id="ocid1.vaultsecret.oc1...")
password_b64 = bundle.data.secret_bundle_content.content
password = base64.b64decode(password_b64).decode("utf-8")
```

**Desde CLI (para scripts de bootstrap):**

```bash
PASSWORD=$(oci secrets secret-bundle get \
  --secret-id <secret_id> \
  --query 'data."secret-bundle-content".content' \
  --raw-output | base64 -d)
```

## Costo aproximado

- **Vault DEFAULT**: ~$0/mes (pago por operaciones, muy poco)
- **Master Key**: ~$1/mes por llave
- **Secrets**: gratis
- **Function idle**: $0 (solo se factura al ejecutarse)
- **Function ejecución**: ~$0.0000002 por invocación → **12 invocaciones/año** = ~$0.000002

**Total lab idle**: <$2/mes.

⚠️ **NO uses `VIRTUAL_PRIVATE`** salvo en producción real — cuesta ~$1000/mes por el HSM dedicado.

## Limpieza

```bash
# Los Vaults tienen deletion delay obligatorio (7-30 días)
# El destroy programa la eliminación pero no la ejecuta inmediatamente
terraform destroy -auto-approve
```

⚠️ **Importante**: Vault y Master Keys **NO se pueden borrar inmediatamente** en OCI (por seguridad). El destroy programa la eliminación tras el waiting period configurado (default 30 días). Puedes acortarlo a 7 días desde la consola OCI o vía CLI.

## Documentación adicional

- **[TROUBLESHOOTING.md](./TROUBLESHOOTING.md)** — errores comunes y sus fixes
- **[DESIGN.md](./DESIGN.md)** — decisiones, comparativa con AWS/HashiCorp Vault, patrones de consumo
