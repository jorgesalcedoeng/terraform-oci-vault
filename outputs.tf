# ============ Vault ============
output "vault_id" {
  value = module.vault.vault_id
}

output "vault_name" {
  value = module.vault.vault_display_name
}

output "master_key_id" {
  value = module.vault.master_key_id
}

# ============ Function ============
output "rotator_function_id" {
  value = module.rotation.function_id
}

output "rotator_function_name" {
  value = module.rotation.function_name
}

output "rotator_repository" {
  value = module.rotation.repository_name
}

# ============ Secrets ============
output "secret_app_password_id" {
  value = module.secrets.app_password_secret_id
}

output "secret_api_token_id" {
  value = module.secrets.api_token_secret_id
}

output "all_secrets" {
  value = module.secrets.secret_ids
}

# ============ CLI Commands ============
output "cli_get_app_password" {
  value       = "oci secrets secret-bundle get --secret-id ${module.secrets.app_password_secret_id} --query 'data.\"secret-bundle-content\".content' --raw-output | base64 -d"
  description = "Comando para obtener el valor actual del app_password"
}

output "cli_manual_rotate_app_password" {
  value       = "oci fn function invoke --function-id ${module.rotation.function_id} --file - --body '{\"secret_id\":\"${module.secrets.app_password_secret_id}\"}'"
  description = "Comando para rotar manualmente el app_password (sin esperar el schedule)"
}

output "next_steps" {
  value = <<-EOT

    ==========================================================
    Vault Lab desplegado. Proximos pasos:

    1. Verificar el valor actual del secret:
       ${module.secrets.app_password_secret_name}

       Comando:
       oci secrets secret-bundle get \\
         --secret-id ${module.secrets.app_password_secret_id} \\
         --query 'data."secret-bundle-content".content' \\
         --raw-output | base64 -d

    2. Rotar manualmente (sin esperar 30 dias):
       oci fn function invoke \\
         --function-id ${module.rotation.function_id} \\
         --file /tmp/rotation-result.json \\
         --body '{"secret_id":"${module.secrets.app_password_secret_id}"}'

       cat /tmp/rotation-result.json

    3. Verificar la nueva version del secret:
       oci vault secret get \\
         --secret-id ${module.secrets.app_password_secret_id} \\
         --query 'data."current-version-number"'

    4. La rotacion automatica ocurre cada ${var.rotation_period_days} dias
       (segun rotation_config del secret).

    ==========================================================
  EOT
}
