terraform {
  required_version = "~> v1.8"

  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.12"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "azurerm" {
  features {
    resource_group {
      prevent_deletion_if_contains_resources = false
    }
  }
}

## Section to provide a random Azure region for the resource group
# This allows us to randomize the region for the resource group.
module "regions" {
  source  = "Azure/avm-utl-regions/azurerm"
  version = "0.15.0"

  location         = "eastus"
  enable_telemetry = var.enable_telemetry
  is_recommended   = true
  use_cached_data  = true
}

# This allows us to randomize the region for the resource group.
resource "random_integer" "region_index" {
  max = length(module.regions.regions) - 1
  min = 0
}

## End of section to provide a random Azure region for the resource group

# This ensures we have unique CAF compliant names for our resources.
module "naming" {
  source  = "Azure/avm-utl-naming/azure"
  version = "0.3.0"
}

resource "azurerm_management_group" "root" {
  name                       = module.naming.management_group.name_unique
  parent_management_group_id = var.parent_management_group_id
}

module "assign_policy_at_management_group" {
  source = "../../"

  location             = module.regions.regions[random_integer.region_index.result].name
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/d8cf8476-a2ec-4916-896e-992351803c44"
  scope                = azurerm_management_group.root.id
  description          = "Keys should have a rotation policy ensuring that their rotation is scheduled within the specified number of days after creation."
  display_name         = "Keys should have a rotation policy ensuring that their rotation is scheduled within the specified number of days after creation."
  # source = "Azure/terraform-azurerm-avm-ptn-policyassignment"
  enable_telemetry = var.enable_telemetry # see variables.tf
  enforce          = "Default"
  identity         = { "type" = "SystemAssigned" }
  name             = "Enforce-GR-Keyvault"
  parameters = {
    maximumDaysToRotate = {
      value = 90
    }
  }
  role_assignments = {
    storage = {
      "role_definition_id_or_name" : "/providers/Microsoft.Authorization/roleDefinitions/ba92f5b4-2d11-453d-a403-e96b0029c9fe", # Storage Blob Data Contributor
      principal_id : "ignored"
    },
    contrib = {
      "role_definition_id_or_name" : "Contributor"
      principal_id : "ignored"
    }
  }
}
