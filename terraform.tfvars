compartment_ocid = "ocid1.compartment.oc1..aaaaaaaa5h4qfutdgbxb5l5t4in54v2i3mufjwngwsnmu42onig3syfu5boq"
project_name     = "vault-lab"

# Vault type:
#   DEFAULT         -> shared HSM, ~gratis (recomendado para lab)
#   VIRTUAL_PRIVATE -> dedicated HSM, ~$1000/mes (produccion enterprise)
vault_type = "DEFAULT"

# La URL de la imagen se completa DESPUES del docker push.
# Ejemplo: iad.ocir.io/idxxxxxxxxx/vault-lab/secret-rotator:1.0.0
rotation_function_image_url = "REEMPLAZAR_DESPUES_DEL_DOCKER_PUSH"

rotation_period_days = 30
