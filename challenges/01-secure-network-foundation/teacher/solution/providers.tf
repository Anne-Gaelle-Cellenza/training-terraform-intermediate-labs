provider "azurerm" {
  # The subscription comes from the ARM_SUBSCRIPTION_ID environment variable.

  # The teacher setup script registers the resource providers.
  resource_provider_registrations = "none"

  features {}
}
