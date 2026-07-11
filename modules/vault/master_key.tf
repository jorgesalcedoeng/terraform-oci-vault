# =====================================================================
# Master Encryption Key (MEK)
#
# Es la llave AES-256 que cifra los secrets internamente. Vault SIEMPRE
# cifra los secrets con una MEK - no hay secrets en clear text.
#
# Rotacion:
#   - AUTO: rota anualmente por defecto (auto_key_rotation_details)
#   - MANUAL: llamas la API para rotar
#
# NOTA: la rotacion de la MEK NO invalida los secrets existentes. Las
# versiones anteriores del cifrado siguen validas para descifrar.
# =====================================================================
resource "oci_kms_key" "master_key" {
  compartment_id      = var.compartment_ocid
  display_name        = "${var.project_name}-master-key"
  management_endpoint = oci_kms_vault.vault.management_endpoint

  key_shape {
    algorithm = "AES"
    length    = 32  # 256 bits (AES-256)
  }

  # Protection mode:
  #   HSM  -> las operaciones criptograficas ocurren dentro del HSM
  #   SOFTWARE -> operaciones en software (mas rapido, menos seguro)
  protection_mode = "SOFTWARE"

  freeform_tags = var.tags
}
