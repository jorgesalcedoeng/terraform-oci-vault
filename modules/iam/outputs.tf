output "dynamic_group_name" {
  value = oci_identity_dynamic_group.rotator_dg.name
}

output "dynamic_group_id" {
  value = oci_identity_dynamic_group.rotator_dg.id
}

output "rotator_policy_id" {
  value = oci_identity_policy.rotator_policy.id
}
