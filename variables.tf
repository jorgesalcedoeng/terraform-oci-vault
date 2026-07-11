variable "compartment_ocid" {
  type        = string
  description = "OCID del compartment donde se crearan los recursos"
}

variable "project_name" {
  type    = string
  default = "vault-lab"
}

# --- Networking ---
variable "vcn_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.0.2.0/24"
}

# --- Vault ---
variable "vault_type" {
  type        = string
  default     = "DEFAULT"
  description = "'DEFAULT' (shared HSM, ~gratis) o 'VIRTUAL_PRIVATE' (dedicated HSM, ~$1000/mes)"
  validation {
    condition     = contains(["DEFAULT", "VIRTUAL_PRIVATE"], var.vault_type)
    error_message = "vault_type debe ser 'DEFAULT' o 'VIRTUAL_PRIVATE'."
  }
}

# --- Rotation Function ---
# URL de la imagen Docker con la Function. Se completa DESPUES del docker push.
variable "rotation_function_image_url" {
  type        = string
  description = "URL en OCIR de la imagen Docker de la Function rotadora"
}

variable "rotation_period_days" {
  type        = number
  default     = 30
  description = "Cada cuantos dias se rotan los secrets (informativo - el schedule real es externo)"
}

variable "tags" {
  type = map(string)
  default = {
    environment = "dev"
    managed_by  = "terraform"
    project     = "vault-lab"
  }
}
