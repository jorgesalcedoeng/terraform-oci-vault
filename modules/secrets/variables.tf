variable "compartment_ocid" { type = string }
variable "project_name" { type = string }

variable "vault_id" { type = string }
variable "master_key_id" { type = string }

# Function que rota los secrets (creada en modulos/rotation)
variable "rotation_function_id" { type = string }

variable "rotation_period_days" {
  type    = number
  default = 30
}

variable "tags" {
  type = map(string)
}
