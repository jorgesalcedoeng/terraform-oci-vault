# =====================================================================
# Policies para el Resource Principal de la Function
#
# La Function necesita:
#   1. Leer el contenido de los secrets (para saber el valor actual)
#   2. Publicar NUEVAS versiones de los secrets
#   3. Usar el Master Key del Vault para descifrar/cifrar
# =====================================================================
resource "oci_identity_policy" "rotator_policy" {
  compartment_id = var.tenancy_ocid
  name           = "${var.project_name}-rotator-policy"
  description    = "Permite a la Function rotadora publicar nuevas versiones de secrets"

  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.rotator_dg.name} to read secret-bundles in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.rotator_dg.name} to manage secret-family in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.rotator_dg.name} to use keys in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.rotator_dg.name} to use key-delegate in compartment id ${var.compartment_ocid}",
  ]

  freeform_tags = var.tags
}

# =====================================================================
# Dynamic Group + Policy para que el SECRET invoque la Function
#
# En OCI, cuando un Vault Secret dispara una Function via rotation_config,
# el principal que hace la invocacion es el SECRET mismo (resource.type
# = 'vaultsecret'). NO existe un service principal como en otros clouds.
#
# Patron oficial (referencia: A-Team Oracle blog):
#   1. Dynamic Group que agrupa los principals de tipo 'vaultsecret'
#   2. Policy que le permite a ese DG invocar Functions
# =====================================================================
resource "oci_identity_dynamic_group" "vault_secret_dg" {
  compartment_id = var.tenancy_ocid
  name           = "${var.project_name}-vaultsecret-dg"
  description    = "Dynamic Group para principals tipo vaultsecret (secrets que invocan Functions)"

  matching_rule = "ALL {resource.type = 'vaultsecret'}"

  freeform_tags = var.tags
}

resource "oci_identity_policy" "vault_invoke_function" {
  compartment_id = var.tenancy_ocid
  name           = "${var.project_name}-vault-invoke-fn"
  description    = "Permite a los Vault Secrets invocar la Function rotadora"

  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.vault_secret_dg.name} to use fn-invocation in compartment id ${var.compartment_ocid}",
    "Allow dynamic-group ${oci_identity_dynamic_group.vault_secret_dg.name} to read fn-function in compartment id ${var.compartment_ocid}",
  ]

  freeform_tags = var.tags
}