variable "compartment_ocid" { type = string }
variable "tenancy_ocid" { type = string }
variable "project_name" { type = string }

variable "tags" {
  type = map(string)
}
