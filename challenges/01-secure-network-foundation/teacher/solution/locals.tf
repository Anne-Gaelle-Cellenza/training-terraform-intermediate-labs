locals {
  project = "snf" # secure network foundation

  # Common ending of most resource names, for example snf-dev-nbe.
  name_suffix = "${local.project}-${var.environment}-${var.suffix}"

  tags = {
    environment = var.environment
    project     = local.project
    owner       = var.suffix
    managed-by  = "terraform"
  }
}
