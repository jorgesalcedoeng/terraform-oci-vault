output "function_id" {
  value = oci_functions_function.rotator.id
}

output "function_name" {
  value = oci_functions_function.rotator.display_name
}

output "function_invoke_endpoint" {
  value = oci_functions_function.rotator.invoke_endpoint
}

output "repository_name" {
  value = oci_artifacts_container_repository.rotator_repo.display_name
}

output "application_id" {
  value = oci_functions_application.rotator_app.id
}
