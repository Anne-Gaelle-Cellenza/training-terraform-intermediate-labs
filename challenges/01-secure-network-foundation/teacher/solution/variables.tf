variable "environment" {
  description = "Environment name."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "suffix" {
  description = "Learner suffix, used to keep resource names apart."
  type        = string
}

variable "location" {
  description = "Azure region for all resources."
  type        = string
}

variable "address_space" {
  description = "Address space of the virtual network."
  type        = list(string)
}

variable "subnets" {
  description = "Subnets keyed by role. Each one gets its own network security group with these rules, keyed by rule name."
  type = map(object({
    address_prefix = string
    nsg_rules = map(object({
      priority                   = number
      direction                  = optional(string, "Inbound")
      access                     = string
      protocol                   = string
      source_port_range          = optional(string, "*")
      destination_port_range     = string
      source_address_prefix      = string
      destination_address_prefix = optional(string, "*")
    }))
  }))
}

variable "vm_subnets" {
  description = "Subnets that get a virtual machine. Each one must be a key of var.subnets."
  type        = set(string)
}

variable "vm_size" {
  description = "Size of the virtual machines. It must be available to the subscription in the region."
  type        = string
}

variable "storage_replication_type" {
  description = "Replication of the storage accounts."
  type        = string

  validation {
    condition     = contains(["LRS", "ZRS"], var.storage_replication_type)
    error_message = "storage_replication_type must be LRS or ZRS."
  }
}
