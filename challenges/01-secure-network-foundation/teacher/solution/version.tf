terraform {
  required_version = "~> 1.13"

  # Partial configuration: the values come from configuration/<env>/backend.hcl.
  backend "azurerm" {}

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.15"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}
