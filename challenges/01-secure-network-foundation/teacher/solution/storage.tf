module "storage" {
  source   = "./modules/storage"
  for_each = toset(["data", "logs"])

  # No hyphens: storage account names only allow lowercase letters and digits.
  name                = "st${local.project}${each.key}${var.environment}${var.suffix}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  replication_type    = var.storage_replication_type
  tags                = local.tags
}
