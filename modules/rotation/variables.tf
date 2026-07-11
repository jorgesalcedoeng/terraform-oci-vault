variable "compartment_ocid" { type = string }
variable "project_name" { type = string }

variable "subnet_id" {
  type        = string
  description = "Subnet privada donde corre la Function"
}

variable "nsg_id" {
  type        = string
  description = "NSG que se aplica a la VNIC de la Function"
}

variable "image_url" {
  type        = string
  description = "URL de la imagen Docker en OCIR"
}

variable "tags" {
  type = map(string)
}
