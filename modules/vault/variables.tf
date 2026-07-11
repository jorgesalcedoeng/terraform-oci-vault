variable "compartment_ocid" { type = string }
variable "project_name" { type = string }

variable "vault_type" {
  type        = string
  description = "DEFAULT o VIRTUAL_PRIVATE"
}

variable "tags" {
  type = map(string)
}
