resource "random_password" "app_password" {
  length           = 32
  special          = true
  override_special = "!@#$%^&*()_+-="
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 2
}

# API token de 24 bytes -> 48 caracteres hex al hexencode.
# random_id genera bytes puros y expone .hex nativamente.
resource "random_id" "api_token" {
  byte_length = 24
}