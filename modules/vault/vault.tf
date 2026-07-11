# =====================================================================
# OCI Vault
#
# Un "Vault" en OCI es el contenedor logico donde viven las Master
# Encryption Keys y los Secrets.
#
# Types:
#   - DEFAULT: shared HSM multi-tenant, ~gratis (por operacion)
#   - VIRTUAL_PRIVATE: HSM dedicado FIPS 140-2 Level 3, ~$1000/mes
#
# Analogia AWS: es el equivalente combinado de KMS + Secrets Manager.
# En AWS son dos servicios separados; en OCI Vault los une.
# =====================================================================
resource "oci_kms_vault" "vault" {
  compartment_id   = var.compartment_ocid
  display_name     = "${var.project_name}-vault"
  vault_type       = var.vault_type

  freeform_tags = var.tags
}
