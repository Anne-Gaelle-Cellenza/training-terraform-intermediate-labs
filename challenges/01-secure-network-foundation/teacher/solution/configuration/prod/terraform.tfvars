environment = "prod"
suffix      = "nbe"
location    = "francecentral"

address_space = ["10.20.0.0/16"]

# An NSG already allows all traffic inside the virtual network (AllowVnetInBound, priority 65000).
# The Deny rules below are what actually restrict it.
subnets = {
  app = {
    address_prefix = "10.20.1.0/24"
    nsg_rules = {
      AllowHttpsFromInternet = {
        priority               = 100
        access                 = "Allow"
        protocol               = "Tcp"
        destination_port_range = "443"
        source_address_prefix  = "Internet"
      }
      AllowSshFromMgmt = {
        priority               = 110
        access                 = "Allow"
        protocol               = "Tcp"
        destination_port_range = "22"
        source_address_prefix  = "10.20.3.0/24" # the mgmt subnet
      }
      DenyOtherSsh = {
        priority               = 120
        access                 = "Deny"
        protocol               = "Tcp"
        destination_port_range = "22"
        source_address_prefix  = "*"
      }
    }
  }

  data = {
    address_prefix = "10.20.2.0/24"
    nsg_rules = {
      AllowFromApp = {
        priority               = 100
        access                 = "Allow"
        protocol               = "*"
        destination_port_range = "*"
        source_address_prefix  = "10.20.1.0/24" # the app subnet
      }
      DenyAllOtherInbound = {
        priority               = 4096
        access                 = "Deny"
        protocol               = "*"
        destination_port_range = "*"
        source_address_prefix  = "*"
      }
    }
  }

  mgmt = {
    address_prefix = "10.20.3.0/24"
    nsg_rules = {
      DenyInboundFromVnet = {
        priority               = 4096
        access                 = "Deny"
        protocol               = "*"
        destination_port_range = "*"
        source_address_prefix  = "VirtualNetwork"
      }
    }
  }
}

# No test machines in production.
vm_subnets = []
vm_size    = "Standard_D2als_v6"

storage_replication_type = "ZRS"
