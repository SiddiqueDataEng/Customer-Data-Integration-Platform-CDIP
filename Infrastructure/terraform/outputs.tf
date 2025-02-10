# =====================================================
# Customer Data Integration Platform (CDIP)
# Terraform Outputs
# Production-Ready Output Values
# =====================================================

# Deployment Information
output "deployment_info" {
  description = "Deployment information and metadata"
  value = {
    timestamp         = formatdate("YYYY-MM-DD hh:mm:ss", timestamp())
    environment       = var.environment
    location         = var.location
    project_name     = var.project_name
    terraform_version = "~> 1.0"
  }
}

# Resource Group
output "resource_group" {
  description = "Resource group information"
  value = {
    name     = azurerm_resource_group.main.name
    id       = azurerm_resource_group.main.id
    location = azurerm_resource_group.main.location
  }
}

# Virtual Network
output "virtual_network" {
  description = "Virtual network information"
  value = {
    id            = azurerm_virtual_network.main.id
    name          = azurerm_virtual_network.main.name
    address_space = azurerm_virtual_network.main.address_space
    subnets = {
      data = {
        id               = azurerm_subnet.data.id
        name             = azurerm_subnet.data.name
        address_prefixes = azurerm_subnet.data.address_prefixes
      }
      compute = {
        id               = azurerm_subnet.compute.id
        name             = azurerm_subnet.compute.name
        address_prefixes = azurerm_subnet.compute.address_prefixes
      }
    }
  }
}

# Key Vault
output "key_vault" {
  description = "Key Vault information"
  value = {
    id        = azurerm_key_vault.main.id
    name      = azurerm_key_vault.main.name
    vault_uri = azurerm_key_vault.main.vault_uri
  }
}

# Data Lake Storage
output "data_lake_storage" {
  description = "Data Lake storage account information"
  value = {
    id                        = azurerm_storage_account.datalake.id
    name                      = azurerm_storage_account.datalake.name
    primary_blob_endpoint     = azurerm_storage_account.datalake.primary_blob_endpoint
    primary_dfs_endpoint      = azurerm_storage_account.datalake.primary_dfs_endpoint
    primary_web_endpoint      = azurerm_storage_account.datalake.primary_web_endpoint
    containers = {
      raw       = azurerm_storage_data_lake_gen2_filesystem.raw.name
      processed = azurerm_storage_data_lake_gen2_filesystem.processed.name
      curated   = azurerm_storage_data_lake_gen2_filesystem.curated.name
    }
  }
}

# Synapse Analytics
output "synapse_workspace" {
  description = "Synapse workspace information"
  value = {
    id                          = azurerm_synapse_workspace.main.id
    name                        = azurerm_synapse_workspace.main.name
    connectivity_endpoints      = azurerm_synapse_workspace.main.connectivity_endpoints
    managed_resource_group_name = azurerm_synapse_workspace.main.managed_resource_group_name
    identity = {
      principal_id = azurerm_synapse_workspace.main.identity[0].principal_id
      tenant_id    = azurerm_synapse_workspace.main.identity[0].tenant_id
    }
  }
}

output "synapse_sql_pool" {
  description = "Synapse SQL pool information"
  value = {
    id       = azurerm_synapse_sql_pool.main.id
    name     = azurerm_synapse_sql_pool.main.name
    sku_name = azurerm_synapse_sql_pool.main.sku_name
  }
}

# Data Factory
output "data_factory" {
  description = "Data Factory information"
  value = {
    id   = azurerm_data_factory.main.id
    name = azurerm_data_factory.main.name
    identity = {
      principal_id = azurerm_data_factory.main.identity[0].principal_id
      tenant_id    = azurerm_data_factory.main.identity[0].tenant_id
    }
  }
}

# Event Hub
output "event_hub" {
  description = "Event Hub information"
  value = {
    namespace = {
      id   = azurerm_eventhub_namespace.main.id
      name = azurerm_eventhub_namespace.main.name
    }
    customer_data_hub = {
      id   = azurerm_eventhub.customer_data.id
      name = azurerm_eventhub.customer_data.name
    }
  }
}

# Machine Learning Workspace
output "ml_workspace" {
  description = "Machine Learning workspace information"
  value = var.enable_ml_workspace ? {
    id            = azurerm_machine_learning_workspace.main.id
    name          = azurerm_machine_learning_workspace.main.name
    discovery_url = azurerm_machine_learning_workspace.main.discovery_url
    identity = {
      principal_id = azurerm_machine_learning_workspace.main.identity[0].principal_id
      tenant_id    = azurerm_machine_learning_workspace.main.identity[0].tenant_id
    }
  } : null
}

# Application Insights
output "application_insights" {
  description = "Application Insights information"
  value = {
    id                    = azurerm_application_insights.main.id
    name                  = azurerm_application_insights.main.name
    instrumentation_key   = azurerm_application_insights.main.instrumentation_key
    connection_string     = azurerm_application_insights.main.connection_string
  }
  sensitive = true
}

# Purview Account
output "purview_account" {
  description = "Purview account information"
  value = var.enable_purview ? {
    id   = azurerm_purview_account.main.id
    name = azurerm_purview_account.main.name
    identity = {
      principal_id = azurerm_purview_account.main.identity[0].principal_id
      tenant_id    = azurerm_purview_account.main.identity[0].tenant_id
    }
  } : null
}

# Azure Kubernetes Service
output "aks_cluster" {
  description = "AKS cluster information"
  value = var.enable_aks ? {
    id                = azurerm_kubernetes_cluster.main.id
    name              = azurerm_kubernetes_cluster.main.name
    kube_config       = azurerm_kubernetes_cluster.main.kube_config
    node_resource_group = azurerm_kubernetes_cluster.main.node_resource_group
    identity = {
      principal_id = azurerm_kubernetes_cluster.main.identity[0].principal_id
      tenant_id    = azurerm_kubernetes_cluster.main.identity[0].tenant_id
    }
  } : null
  sensitive = true
}

# Container Registry
output "container_registry" {
  description = "Container Registry information"
  value = {
    id           = azurerm_container_registry.main.id
    name         = azurerm_container_registry.main.name
    login_server = azurerm_container_registry.main.login_server
    admin_username = azurerm_container_registry.main.admin_username
  }
}

# Connection Strings (Sensitive)
output "connection_strings" {
  description = "Connection strings for services"
  value = {
    synapse_workspace = "https://${azurerm_synapse_workspace.main.name}.dev.azuresynapse.net"
    synapse_sql_pool = "Server=tcp:${azurerm_synapse_workspace.main.name}.sql.azuresynapse.net,1433;Database=${azurerm_synapse_sql_pool.main.name};"
    synapse_sql_ondemand = "Server=tcp:${azurerm_synapse_workspace.main.name}-ondemand.sql.azuresynapse.net,1433;Database=master;"
    data_lake_dfs = azurerm_storage_account.datalake.primary_dfs_endpoint
    data_lake_blob = azurerm_storage_account.datalake.primary_blob_endpoint
    event_hub = azurerm_eventhub_namespace.main.default_primary_connection_string
    key_vault = azurerm_key_vault.main.vault_uri
  }
  sensitive = true
}

# Service Endpoints
output "endpoints" {
  description = "Service endpoints and URLs"
  value = {
    synapse_studio = "https://${azurerm_synapse_workspace.main.name}.dev.azuresynapse.net"
    data_factory = "https://${azurerm_data_factory.main.name}.${var.location}.datafactory.azure.net"
    ml_studio = var.enable_ml_workspace ? "https://ml.azure.com/workspaces/${azurerm_machine_learning_workspace.main.id}" : null
    purview_studio = var.enable_purview ? "https://web.purview.azure.com/resource/${azurerm_purview_account.main.id}" : null
    container_registry = azurerm_container_registry.main.login_server
    key_vault = azurerm_key_vault.main.vault_uri
  }
}

# Security Information
output "security" {
  description = "Security configuration information"
  value = {
    key_vault_enabled = true
    rbac_enabled = true
    private_endpoints_enabled = var.enable_private_endpoints
    managed_identities = {
      synapse = azurerm_synapse_workspace.main.identity[0].principal_id
      data_factory = azurerm_data_factory.main.identity[0].principal_id
      ml_workspace = var.enable_ml_workspace ? azurerm_machine_learning_workspace.main.identity[0].principal_id : null
      purview = var.enable_purview ? azurerm_purview_account.main.identity[0].principal_id : null
      aks = var.enable_aks ? azurerm_kubernetes_cluster.main.identity[0].principal_id : null
    }
  }
}

# Cost Management
output "cost_management" {
  description = "Cost management information"
  value = {
    monthly_budget_limit = var.monthly_budget_limit
    synapse_sql_pool_sku = azurerm_synapse_sql_pool.main.sku_name
    storage_replication = azurerm_storage_account.datalake.account_replication_type
    environment_tier = var.environment
  }
}

# Performance Configuration
output "performance" {
  description = "Performance configuration information"
  value = {
    synapse_sql_pool_sku = azurerm_synapse_sql_pool.main.sku_name
    storage_account_tier = azurerm_storage_account.datalake.account_tier
    storage_replication = azurerm_storage_account.datalake.account_replication_type
    event_hub_capacity = azurerm_eventhub_namespace.main.capacity
    aks_node_count = var.enable_aks ? var.aks_node_count : null
    aks_vm_size = var.enable_aks ? var.aks_vm_size : null
  }
}

# Network Configuration
output "network" {
  description = "Network configuration information"
  value = {
    virtual_network_id = azurerm_virtual_network.main.id
    data_subnet_id = azurerm_subnet.data.id
    compute_subnet_id = azurerm_subnet.compute.id
    private_endpoints_enabled = var.enable_private_endpoints
    network_security_enabled = true
  }
}

# Quick Start Information
output "quick_start" {
  description = "Quick start information for users"
  value = {
    next_steps = [
      "1. Access Synapse Studio: https://${azurerm_synapse_workspace.main.name}.dev.azuresynapse.net",
      "2. Access Data Factory: https://${azurerm_data_factory.main.name}.${var.location}.datafactory.azure.net",
      "3. Upload data to Data Lake: ${azurerm_storage_account.datalake.primary_dfs_endpoint}",
      var.enable_ml_workspace ? "4. Access ML Studio: https://ml.azure.com/workspaces/${azurerm_machine_learning_workspace.main.id}" : "4. ML workspace not enabled",
      var.enable_purview ? "5. Access Purview Studio: https://web.purview.azure.com/resource/${azurerm_purview_account.main.id}" : "5. Purview not enabled",
      "6. View Key Vault: ${azurerm_key_vault.main.vault_uri}"
    ]
    documentation = "https://github.com/enterprise/customer-data-integration-platform/docs"
    support = "https://github.com/enterprise/customer-data-integration-platform/issues"
  }
}

# Resource Summary
output "resource_summary" {
  description = "Summary of deployed resources"
  value = {
    resource_group = azurerm_resource_group.main.name
    synapse_workspace = azurerm_synapse_workspace.main.name
    data_factory = azurerm_data_factory.main.name
    data_lake_storage = azurerm_storage_account.datalake.name
    event_hub_namespace = azurerm_eventhub_namespace.main.name
    key_vault = azurerm_key_vault.main.name
    ml_workspace = var.enable_ml_workspace ? azurerm_machine_learning_workspace.main.name : "Not deployed"
    purview_account = var.enable_purview ? azurerm_purview_account.main.name : "Not deployed"
    aks_cluster = var.enable_aks ? azurerm_kubernetes_cluster.main.name : "Not deployed"
    container_registry = azurerm_container_registry.main.name
    estimated_monthly_cost = var.environment == "prod" ? "$3000-8000" : var.environment == "staging" ? "$1000-3000" : "$500-1500"
  }
}

# Environment Configuration
output "environment_config" {
  description = "Environment configuration summary"
  value = {
    environment = var.environment
    location = var.location
    project_name = var.project_name
    customer_count = var.customer_count
    daily_data_volume_tb = var.daily_data_volume_tb
    features_enabled = {
      ml_workspace = var.enable_ml_workspace
      purview = var.enable_purview
      aks = var.enable_aks
      private_endpoints = var.enable_private_endpoints
    }
  }
}