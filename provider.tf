provider "oci" {
  config_file_profile = "DEFAULT"
}

# Lee el tenancy_ocid del ~/.oci/config del profile DEFAULT
# (Dynamic Groups y algunas Policies viven en tenancy).
data "external" "oci_config" {
  program = ["bash", "-c", <<-EOT
    TENANCY=$(awk '/^\[DEFAULT\]/{f=1;next} /^\[/{f=0} f && /^tenancy/{gsub(/[ \t]/,"",$0); split($0,a,"="); print a[2]; exit}' ~/.oci/config)
    printf '{"tenancy":"%s"}' "$TENANCY"
  EOT
  ]
}

locals {
  tenancy_ocid = data.external.oci_config.result.tenancy
}
