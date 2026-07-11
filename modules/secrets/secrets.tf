# =====================================================================
# Secrets con rotacion automatica
#
# rotation_config con target_system_details apunta a la Function que
# hara la rotacion. Vault llamara a esa Function cada
# `rotation_interval` (ISO 8601 format).
#
# Esto es el mecanismo NATIVO de rotacion en OCI Vault - no requiere
# scheduler externo. La Function recibe metadata del secret y publica
# una nueva version.
# =====================================================================

# ---------- Secret 1: App Password ----------
resource "oci_vault_secret" "app_password" {
  compartment_id = var.compartment_ocid
  vault_id       = var.vault_id
  key_id         = var.master_key_id
  secret_name    = "${var.project_name}-app-password"
  description    = "Password de aplicacion, rotado cada ${var.rotation_period_days} dias"

  secret_content {
    content_type = "BASE64"
    content      = base64encode(random_password.app_password.result)
    stage        = "CURRENT"
  }

  # Rotacion nativa: dispara la Function cada N dias
  rotation_config {
    target_system_details {
      target_system_type = "FUNCTION"
      function_id        = var.rotation_function_id
    }
    is_scheduled_rotation_enabled = true
    # ISO 8601: P30D = 30 dias
    rotation_interval = "P${var.rotation_period_days}D"
  }

  # Metadata que la Function puede leer para saber que tipo de secret rotar
  metadata = {
    "secret_type" = "password"
    "length"      = "32"
  }

  freeform_tags = var.tags

  # Ignore el contenido despues de la primera creacion - la Function
  # se encarga de las siguientes versiones.
  lifecycle {
    ignore_changes = [secret_content]
  }
}

# ---------- Secret 2: API Token ----------
resource "oci_vault_secret" "api_token" {
  compartment_id = var.compartment_ocid
  vault_id       = var.vault_id
  key_id         = var.master_key_id
  secret_name    = "${var.project_name}-api-token"
  description    = "API token de servicio externo, rotado cada ${var.rotation_period_days} dias"

  secret_content {
    content_type = "BASE64"
    content = base64encode(random_id.api_token.hex)
    stage        = "CURRENT"
  }

  rotation_config {
    target_system_details {
      target_system_type = "FUNCTION"
      function_id        = var.rotation_function_id
    }
    is_scheduled_rotation_enabled = true
    rotation_interval             = "P${var.rotation_period_days}D"
  }

  metadata = {
    "secret_type" = "api_token"
    "length"      = "48"
  }

  freeform_tags = var.tags

  lifecycle {
    ignore_changes = [secret_content]
  }
}
