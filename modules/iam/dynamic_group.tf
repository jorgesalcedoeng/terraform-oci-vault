# =====================================================================
# Dynamic Group: agrupa las Functions del compartment del proyecto
#
# Los Dynamic Groups viven en TENANCY (no en un compartment).
# =====================================================================
resource "oci_identity_dynamic_group" "rotator_dg" {
  compartment_id = var.tenancy_ocid
  name           = "${var.project_name}-rotator-dg"
  description    = "Dynamic Group para la Function rotadora de secrets"

  matching_rule = "ALL {resource.type = 'fnfunc', resource.compartment.id = '${var.compartment_ocid}'}"

  freeform_tags = var.tags
}
