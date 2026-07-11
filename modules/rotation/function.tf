# =====================================================================
# La Function rotadora
#
# La imagen (image_url) debe existir en OCIR ANTES del apply. Ver README
# seccion "Docker push" para los comandos.
# =====================================================================
resource "oci_functions_function" "rotator" {
  application_id = oci_functions_application.rotator_app.id
  display_name   = "secret-rotator"

  image              = var.image_url
  memory_in_mbs      = 256
  timeout_in_seconds = 120

  freeform_tags = var.tags
}
