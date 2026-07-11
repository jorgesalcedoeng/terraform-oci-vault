# =====================================================================
# Repositorio OCIR para la imagen de la Function
#
# NOTA IMPORTANTE (aprendida en labs anteriores): OCIR crea el repo
# AUTOMATICAMENTE al recibir el primer docker push. Si haces push antes
# de terraform apply, hay que importarlo al state.
# Ver TROUBLESHOOTING.md.
# =====================================================================
resource "oci_artifacts_container_repository" "rotator_repo" {
  compartment_id = var.compartment_ocid
  display_name   = "${var.project_name}/secret-rotator"
  is_public      = false

  freeform_tags = var.tags
}
