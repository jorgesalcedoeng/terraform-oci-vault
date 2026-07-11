output "vault_id" {
  value = oci_kms_vault.vault.id
}

output "vault_display_name" {
  value = oci_kms_vault.vault.display_name
}

output "management_endpoint" {
  value = oci_kms_vault.vault.management_endpoint
}

output "secrets_management_endpoint" {
  value = oci_kms_vault.vault.crypto_endpoint
}

output "master_key_id" {
  value = oci_kms_key.master_key.id
}
