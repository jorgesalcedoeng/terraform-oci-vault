# 🐛 Troubleshooting

Errores comunes al desplegar el lab Vault + Rotación, con fixes probados.

## 1. `409 NAMESPACE_CONFLICT` al crear el repo OCIR

**Síntoma:** Terraform apply falla con:
```
Error: 409-NAMESPACE_CONFLICT, Repository already exists.
```

**Causa:** OCIR **crea el repo automáticamente** al recibir el primer `docker push`. Si hiciste push antes de `terraform apply`, Terraform intenta crearlo y choca.

**Fix — importar el repo al state:**

```bash
TENANCY=$(grep '^tenancy' ~/.oci/config | head -1 | cut -d'=' -f2 | tr -d ' ')

# Buscar el OCID del repo
oci artifacts container repository list \
  --compartment-id $TENANCY \
  --query 'data.items[?"display-name"==`vault-lab/secret-rotator`].id' \
  --raw-output

# Importar (reemplaza <REPO_OCID>)
terraform import module.rotation.oci_artifacts_container_repository.rotator_repo <REPO_OCID>

# Reintentar apply
terraform apply -auto-approve
```

**Prevención:** Sigue el orden del README (Fase 2 crea el repo antes del push).

---

## 2. `Container failed to initialize` — ENTRYPOINT del fdk

**Síntoma:** La Function crashea al arrancar:
```
"code": "FunctionInvokeContainerInitFail",
```

**Causa:** Los ejemplos oficiales de OCI usan `ENTRYPOINT ["/python/bin/fdk", ...]`, pero al instalar con `pip install --target /python/`, el binario queda en `/python/fdk/scripts/fdk.py`. Ejecutarlo directamente causa **circular import**.

**Fix:** El `Dockerfile` de este lab ya tiene el ENTRYPOINT correcto:

```dockerfile
ENTRYPOINT ["python3.11", "-c", "from fdk.scripts.fdk import main; main()", "/function/func.py", "handler"]
```

Si estás usando otro Dockerfile, cambia el ENTRYPOINT por ese.

---

## 3. `response.Response(ctx=None, ...)` crashea

**Síntoma:** 502 Bad Gateway en cada invocación:
```
AttributeError: 'NoneType' object has no attribute 'SetResponseHeaders'
```

**Causa:** Muchos ejemplos hardcodean `ctx=None` en `response.Response()`. Funciona en tests locales, pero **crashea en runtime** porque el fdk necesita el `ctx` real.

**Fix:** Este lab ya pasa el `ctx` correctamente (`response.Response(ctx, ...)`). Si modificas el código, asegúrate de propagar el `ctx` del handler.

---

## 4. `NotAuthorizedOrNotFound` al leer secret desde la Function

**Síntoma:** La Function loguea:
```
oci.exceptions.ServiceError: NotAuthorizedOrNotFound
```

**Causa:** Las policies IAM tardan **1-2 minutos** en propagarse después del `terraform apply`. Si invocas la Function inmediatamente, el Resource Principal aún no tiene permisos efectivos.

**Fix:** Espera 2 minutos y reintenta. Si sigue fallando:

```bash
# Verificar que el Dynamic Group tiene el matching_rule correcto
oci iam dynamic-group get \
  --dynamic-group-id $(terraform output -raw dynamic_group_id 2>/dev/null) \
  --query 'data."matching-rule"'

# Verificar que la policy existe y tiene los statements
oci iam policy list \
  --compartment-id $(grep '^tenancy' ~/.oci/config | head -1 | cut -d'=' -f2 | tr -d ' ') \
  --name "vault-lab-rotator-policy" \
  --query 'data[0].statements'
```

Si el matching rule apunta al compartment correcto y la policy tiene 4 statements (read secret-bundles, manage secret-family, use keys, use key-delegate), es solo cuestión de esperar.

---

## 5. Vault dice "creating..." indefinidamente

**Síntoma:** `terraform apply` se queda esperando el Vault por >10 minutos.

**Causa:** Los Vaults en OCI tienen un provisioning time de **5-8 minutos típico** (más lento que otros recursos). Si es un `VIRTUAL_PRIVATE` (HSM dedicado), puede tardar hasta **20 minutos**.

**Fix:** Paciencia. NO canceles el apply. Si supera 20 minutos:

```bash
# Ver estado del Vault
oci kms management vault get \
  --vault-id $(terraform output -raw vault_id 2>/dev/null) \
  --query 'data."lifecycle-state"'
```

Estados esperados: `CREATING` → `ACTIVE`. Si queda en `CREATING` >30 min, abre un ticket con Oracle Support.

---

## 6. `Rotation failed` en el output de la Function

**Síntoma:** La Function retorna 500 con error del SDK:
```
oci.exceptions.ServiceError: 400, InvalidParameter
```

**Causas comunes:**

### Causa A: metadata mal formada

Los `metadata` del secret deben ser strings, no números:

```hcl
# ❌ MAL
metadata = {
  "length" = 32  # número
}

# ✅ BIEN
metadata = {
  "length" = "32"  # string
}
```

### Causa B: secret content NO base64

El `update_secret` requiere `content_type = "BASE64"` y el content debe ser base64 real:

```python
# ✅ BIEN
new_value_b64 = base64.b64encode(new_value.encode("utf-8")).decode("utf-8")

# ❌ MAL
new_value_b64 = new_value  # plain text
```

---

## 7. No puedo destruir el Vault: "waiting period active"

**Síntoma:** `terraform destroy` marca el Vault como `PENDING_DELETION` pero no lo borra.

**Causa:** Vaults tienen un **deletion waiting period obligatorio** (mínimo 7 días, máximo 30 días) para evitar borrados accidentales. Esto es diseño intencional — si borraras el Vault por error, perderías el acceso a todos los datos cifrados con esas llaves.

**Fix — dos opciones:**

### Opción A: dejar que expire el waiting period

Después del `terraform destroy`, el Vault queda en `PENDING_DELETION`. Tras 7-30 días (según lo configurado) se borra solo. No cuesta nada durante ese tiempo (los recursos ya no operan).

### Opción B: cancelar la eliminación programada y forzar recreate

```bash
# Cancelar deletion programada
oci kms management vault cancel-deletion \
  --vault-id <vault_ocid>

# Ahora puedes reusarlo o re-schedule
```

⚠️ En OCI Free Tier, cada Vault deletion cuenta contra un pequeño límite. No borres/recrees Vaults en loops de testing.

---

## 8. `oci fn function invoke` se cuelga infinitamente

**Síntoma:** El comando no responde ni con Ctrl+C después de 60s.

**Causa:** Cold start de la Function (primera invocación después de idle). Python en OCI Functions tiene cold starts de 15-30s la primera vez y hasta 60s si la Function tuvo un update reciente.

**Fix:** Espera pacientemente. Si supera 2 minutos, mata con Ctrl+C y reintentá — la segunda invocación siempre es más rápida porque el container ya está warm.

Alternativamente:

```bash
# Aumentar el timeout del comando OCI CLI
oci --request-timeout 180 fn function invoke ...
```

---

## Healthcheck completo del stack

```bash
# 1. Vault activo?
oci kms management vault get \
  --vault-id $(terraform output -raw vault_id) \
  --query 'data."lifecycle-state"'
# Esperado: ACTIVE

# 2. Master Key activo?
oci kms management key list \
  --compartment-id $(grep '^compartment_ocid' terraform.tfvars | cut -d'"' -f2) \
  --management-endpoint $(oci kms management vault get --vault-id $(terraform output -raw vault_id) --query 'data."management-endpoint"' --raw-output) \
  --query 'data[0]."lifecycle-state"'
# Esperado: ENABLED

# 3. Secrets activos?
oci vault secret list \
  --compartment-id $(grep '^compartment_ocid' terraform.tfvars | cut -d'"' -f2) \
  --query 'data[*].{name:"secret-name",state:"lifecycle-state"}' \
  --output table

# 4. Function activa?
oci fn function get \
  --function-id $(terraform output -raw rotator_function_id) \
  --query 'data."lifecycle-state"'
# Esperado: ACTIVE

# 5. Dynamic Group matching correcto?
oci iam dynamic-group get \
  --dynamic-group-id $(terraform output -raw dynamic_group_id 2>/dev/null) \
  --query 'data."matching-rule"'
```
