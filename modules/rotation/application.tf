# =====================================================================
# Function Application - contenedor logico de la Function
# =====================================================================
resource "oci_functions_application" "rotator_app" {
  compartment_id = var.compartment_ocid
  display_name   = "${var.project_name}-rotator-app"

  subnet_ids = [var.subnet_id]

  network_security_group_ids = [var.nsg_id]

  config = {
    "APP_NAME" = var.project_name
  }

  freeform_tags = var.tags
}
