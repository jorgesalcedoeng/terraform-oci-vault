# 🏗️ Design & Concepts — OCI Vault + Rotation

## Arquitectura conceptual

OCI Vault combina **dos servicios que en AWS están separados**: KMS (llaves de cifrado) y Secrets Manager (secretos). En OCI viven en un único servicio con una jerarquía clara:

```
Vault (contenedor)
  ├── Master Encryption Keys (MEK)
  │   ├── AES-256, RSA, ECDSA
  │   └── Cifran los secrets internamente
  │
  └── Secrets
      ├── Cada uno tiene N versiones (histórico automático)
      ├── Cifrados con un MEK del vault
      ├── Metadata opcional (labels)
      └── Rotation config (opcional)
```

## Decisiones de diseño

### ¿Por qué `SOFTWARE` protection mode y no `HSM`?

Cada llave tiene un `protection_mode`:

- **`SOFTWARE`**: las operaciones criptográficas ocurren en software. Más rápidas, ~10x cheaper por operación.
- **`HSM`**: las operaciones ocurren dentro del HSM certificado FIPS 140-2. Más seguras, más lentas.

Para un lab: **`SOFTWARE` es lo correcto**. Menos costo, misma experiencia funcional.

Para producción con compliance estricto (finanzas, healthcare, gobierno): **`HSM`**.

### ¿Por qué `vault_type = "DEFAULT"` y no `VIRTUAL_PRIVATE`?

- **`DEFAULT`**: shared HSM multi-tenant. **Gratis** (pagas por operaciones, muy poco).
- **`VIRTUAL_PRIVATE`**: HSM dedicado FIPS 140-2 Level 3. **~$1000/mes**.

Para labs y producción de bajo/medio riesgo → `DEFAULT`.
Para producción enterprise con compliance PCI-DSS Level 1, HIPAA, etc. → `VIRTUAL_PRIVATE`.

**No cambies a VIRTUAL_PRIVATE en un lab por curiosidad**: el HSM se factura desde el momento de creación aunque no lo uses.

### ¿Por qué `rotation_config` con Function y no scheduled Function?

OCI tiene dos formas de "rotar secrets con schedule":

**Opción A — Nativa (esta implementación):**
```hcl
rotation_config {
  target_system_details {
    target_system_type = "FUNCTION"
    function_id        = <fn_ocid>
  }
  is_scheduled_rotation_enabled = true
  rotation_interval             = "P30D"
}
```

Vault dispara la Function automáticamente. **Un solo `rotation_config` por secret**, sin schedulers externos.

**Opción B — Externa (con OCI Resource Scheduler o CRON externo):**
Un scheduler dispara la Function que a su vez rota los secrets. Requiere:
- Resource Scheduler O GitHub Actions O cron en una VM
- Lógica en la Function para iterar todos los secrets

**Elegimos A** porque:
- Es el mecanismo **oficial** de Vault
- No requiere scheduler adicional
- El `rotation_interval` viaja con el secret (declarativo)
- Es idempotente y self-healing (si el trigger falla, Vault reintenta)

**Limitación de A**: solo dispara **una Function por secret**. Si necesitas lógica compleja (ej: rotar credenciales en un servicio externo primero), esa lógica va DENTRO de la Function.

### ¿Por qué `lifecycle { ignore_changes = [secret_content] }`?

Cuando Terraform crea el secret, define el contenido inicial (`base64encode(random_password.result)`).

Después de la primera creación, la Function empieza a publicar nuevas versiones. Sin `ignore_changes`, cada `terraform apply` posterior detectaría "drift" (el contenido cambió) y **sobrescribiría con el valor original** — anulando la rotación.

`ignore_changes = [secret_content]` le dice a Terraform: "el contenido puede cambiar fuera de Terraform, no lo re-apliques".

**Trade-off:** si necesitas cambiar deliberadamente el contenido vía Terraform después de crear el secret, tendrás que quitar temporalmente el ignore_changes o usar `-replace`.

### ¿Por qué `random_password` en Terraform y no directo en la Function?

**Contenido inicial** del secret viene de `random_password` en Terraform porque:
1. Es determinístico dentro del state (útil para debugging)
2. Terraform tiene visibilidad del valor cuando se crea (sabe cuándo cambió)
3. Simplifica el bootstrap (no requires que la Function esté funcionando antes)

**Rotaciones posteriores** vienen de la Function porque:
1. Terraform no puede actualizar `secret_content` sin trigger de recreate
2. La Function corre con Resource Principal (no expone valores en logs)
3. Los nuevos valores nunca tocan el tfstate

Este split es intencional: Terraform bootstrappea, la Function opera.

## Resource Principal vs API Keys

En OCI, hay **3 formas** de autenticar código contra APIs:

| Método | Cuándo se usa | Este lab |
|---|---|---|
| **API Keys** | Scripts locales, CI/CD externo | ❌ |
| **Instance Principal** | VMs de OCI (compute) | ❌ |
| **Resource Principal** | Functions, OKE workloads | ✅ |

La Function usa **Resource Principal**: obtiene un token temporal via el runtime environment, sin credenciales hardcodeadas. Es equivalente a IAM Role de AWS Lambda.

## Rotación real vs simulada

Este lab **simula** rotación: la Function genera un valor random y lo publica, pero **no actualiza ningún servicio externo**.

**Rotación real** en producción implicaría:

```python
def rotate_database_password(secret_id):
    # 1. Generar nuevo password
    new_password = generate_password(32)
    
    # 2. Actualizar el servicio externo PRIMERO
    db_client.change_password("app_user", new_password)
    
    # 3. Solo si el paso 2 tuvo éxito, publicar en Vault
    if db_client.verify_password("app_user", new_password):
        publish_new_version(secret_id, new_password)
    else:
        raise Exception("Rotation failed - password change in DB failed")
```

El patrón "**dual write con rollback**" es lo que hace HashiCorp Vault dynamic secrets y AWS Secrets Manager Lambda rotation. En este lab lo simplificamos porque el foco es la mecánica de Vault, no la orquestación con servicios externos.

## Comparativa: OCI Vault vs HashiCorp Vault vs AWS

| Aspecto | OCI Vault | HashiCorp Vault | AWS Secrets Manager |
|---|---|---|---|
| Modelo | Managed | Self-hosted o HCP | Managed |
| Costo | ~$0/mes DEFAULT<br>~$1000/mes VIRTUAL_PRIVATE | Free self-hosted<br>~$0.03/hr HCP | ~$0.40/secret/mes |
| Auth methods | OCI IAM, Instance/Resource Principal | 30+ (LDAP, JWT, K8s, AWS, etc.) | IAM |
| Secrets dinámicos | ❌ (versioned) | ✅ (DB creds on-demand) | ❌ (versioned) |
| Rotation | Function trigger | Trigger + built-in engines | Lambda function |
| Cross-cloud | ❌ (OCI only) | ✅ (multi-cloud nativo) | ❌ (AWS only) |
| KMS underlying | OCI KMS | Múltiples backends | AWS KMS |
| Audit logs | OCI Audit | Audit devices propios | CloudTrail |

**Cuándo usar cada uno:**

- **OCI Vault** — workloads 100% en OCI, quieres managed, sin costo fijo mensual grande
- **HashiCorp Vault** — multi-cloud, secretos dinámicos, muchos auth methods, tienes DevOps team para operarlo
- **AWS Secrets Manager** — workloads 100% en AWS, quieres simplicidad, aceptas el precio por secret

Para Manantial trabajando con múltiples clientes en OCI + AWS: **HashiCorp Vault self-hosted** en un cluster central sería probablemente la mejor opción a mediano plazo. **OCI Vault** funciona bien para workloads OCI-only.

## Sobre la limitación del scheduler externo

Si quieres disparar la Function con cron custom (por ejemplo cada primer lunes del mes), OCI **no tiene un servicio de "EventBridge Rule"** directo como AWS. Alternativas:

**1. GitHub Actions con cron:**

```yaml
on:
  schedule:
    - cron: '0 0 1 * *'  # primer día de cada mes
jobs:
  rotate:
    steps:
      - run: oci fn function invoke --function-id ... --body '{...}'
```

**2. Cron en una VM tiny:**

```bash
0 0 1 * * oci fn function invoke --function-id ... --body '{"secret_id":"..."}'
```

**3. OCI Resource Scheduler + Function:**

⚠️ OCI Resource Scheduler solo hace START/STOP de VMs y otros recursos. NO invoca Functions custom.

**4. `rotation_config` nativo de Vault (este lab):**

La mejor opción para el caso "rotar un secret cada N días" — no requiere scheduler externo.

## Métricas útiles para monitorear

En producción, agregarías:

- `secrets_rotation_success_total` — contador de rotaciones exitosas
- `secrets_rotation_failure_total` — contador de fallos por secret
- `secret_age_days` — histograma de "edad" de la versión CURRENT
- `secret_versions_count` — cuántas versiones históricas hay por secret

OCI Vault no expone estas métricas directamente en Monitoring, pero puedes agregar `logging.info()` en la Function y agregar con Logging Analytics o external observability.

## Referencias

- [OCI Vault documentation](https://docs.oracle.com/iaas/Content/KeyManagement/Concepts/keyoverview.htm)
- [Secret rotation with Functions](https://docs.oracle.com/iaas/Content/KeyManagement/Tasks/rotatingsecrets.htm)
- [Resource Principal signers](https://docs.oracle.com/iaas/tools/python/latest/sdk_behaviors/resource_principals.html)
- [HashiCorp Vault documentation](https://developer.hashicorp.com/vault/docs)
