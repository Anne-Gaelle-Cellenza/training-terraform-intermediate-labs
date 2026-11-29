variable "name" {
  description = "Globally unique storage account name: lowercase letters and digits only."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.name))
    error_message = "name must be 3 to 24 lowercase letters or digits."
  }
}

variable "resource_group_name" {
  description = "Resource group of the storage account."
  type        = string
}

variable "location" {
  description = "Azure region of the storage account."
  type        = string
}

variable "replication_type" {
  description = "Replication type, for example LRS or ZRS."
  type        = string
}

variable "tags" {
  description = "Tags of the storage account."
  type        = map(string)
}
