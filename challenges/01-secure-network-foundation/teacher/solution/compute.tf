# One small Linux VM in each listed subnet, used to test the network rules.
# They have no public IP.

resource "azurerm_network_interface" "this" {
  for_each = var.vm_subnets

  name                = "nic-${each.key}-${local.name_suffix}"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.this[each.key].id
    private_ip_address_allocation = "Dynamic"
  }
}

# Azure requires a key or a password to create a Linux VM. Generating the key keeps it out of the code,
# but the private key is stored in the state.
resource "tls_private_key" "vm" {
  count = length(var.vm_subnets) > 0 ? 1 : 0 # no VM, no key

  algorithm = "ED25519"
}

resource "azurerm_linux_virtual_machine" "this" {
  for_each = var.vm_subnets

  name                  = "vm-${each.key}-${local.name_suffix}"
  location              = azurerm_resource_group.this.location
  resource_group_name   = azurerm_resource_group.this.name
  size                  = var.vm_size
  admin_username        = "azureuser"
  network_interface_ids = [azurerm_network_interface.this[each.key].id]
  tags                  = local.tags

  admin_ssh_key {
    username   = "azureuser"
    public_key = tls_private_key.vm[0].public_key_openssh
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}
