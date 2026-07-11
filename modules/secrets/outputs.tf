output "app_password_secret_id" {
  value = oci_vault_secret.app_password.id
}

output "app_password_secret_name" {
  value = oci_vault_secret.app_password.secret_name
}

output "api_token_secret_id" {
  value = oci_vault_secret.api_token.id
}

output "api_token_secret_name" {
  value = oci_vault_secret.api_token.secret_name
}

output "secret_ids" {
  value = {
    app_password = oci_vault_secret.app_password.id
    api_token    = oci_vault_secret.api_token.id
  }
  description = "Lista de OCIDs de todos los secrets creados"
}
