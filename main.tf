# =====================================================================
# OCI Vault Lab: Secrets con rotacion automatica
#
# Componentes:
#   1. Network      - VCN + subnets + NSG (modulo base oci-fs)
#   2. Vault        - Vault + Master Encryption Key
#   3. IAM          - Dynamic Group + Policies para la Function
#   4. Rotation     - OCIR + Application + Function
#   5. Secrets      - Los secrets con rotation_config apuntando a la Function
# =====================================================================

module "network" {
  source = "./modules/network"

  compartment_ocid    = var.compartment_ocid
  project_name        = var.project_name
  vcn_cidr            = var.vcn_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr

  tags = var.tags
}

module "vault" {
  source = "./modules/vault"

  compartment_ocid = var.compartment_ocid
  project_name     = var.project_name
  vault_type       = var.vault_type

  tags = var.tags
}

module "iam" {
  source = "./modules/iam"

  compartment_ocid = var.compartment_ocid
  tenancy_ocid     = local.tenancy_ocid
  project_name     = var.project_name

  tags = var.tags
}

module "rotation" {
  source = "./modules/rotation"

  compartment_ocid = var.compartment_ocid
  project_name     = var.project_name

  # La Function corre en subnet privada (egress a OCI services via NAT)
  subnet_id = module.network.private_subnet_id
  nsg_id    = module.network.private_nsg_id

  image_url = var.rotation_function_image_url

  tags = var.tags

  depends_on = [module.iam]
}

module "secrets" {
  source = "./modules/secrets"

  compartment_ocid = var.compartment_ocid
  project_name     = var.project_name

  vault_id      = module.vault.vault_id
  master_key_id = module.vault.master_key_id

  rotation_function_id = module.rotation.function_id
  rotation_period_days = var.rotation_period_days

  tags = var.tags

  depends_on = [module.iam, module.rotation]
}
