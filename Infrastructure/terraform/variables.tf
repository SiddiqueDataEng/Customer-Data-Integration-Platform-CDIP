# =====================================================
# Customer Data Integration Platform (CDIP)
# Terraform Variables
# Production-Ready Configuration Variables
# =====================================================

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "prod"
  
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "location" {
  description = "Azure region for deployment"
  type        = string
  default     = "East US"
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "datafusion-hub"
  
  validation {
    condition     = length(var.project_name) >= 3 && length(var.project_name) <= 20
    error_message = "Project name must be between 3 and 20 characters."
  }
}

variable "customer_count" {
  description = "Expected customer count for sizing"
  type        = number
  default     = 10000000
  
  validation {
    condition     = var.customer_count > 0
    error_message = "Customer count must be greater than 0."
  }
}

variable "daily_data_volume_tb" {
  description = "Daily data volume in TB for sizing"
  type        = number
  default     = 1
  
  validation {
    condition     = var.daily_data_volume_tb > 0
    error_message = "Daily data volume must be greater than 0."
  }
}

# SQL Configuration
variable "sql_admin_username" {
  description = "SQL Administrator username"
  type        = string
  default     = "sqladmin"
  
  validation {
    condition     = length(var.sql_admin_username) >= 4 && length(var.sql_admin_username) <= 16
    error_message = "SQL admin username must be between 4 and 16 characters."
  }
}

variable "sql_admin_password" {
  description = "SQL Administrator password"
  type        = string
  sensitive   = true
  
  validation {
    condition     = length(var.sql_admin_password) >= 12
    error_message = "SQL admin password must be at least 12 characters long."
  }
}

# Synapse Configuration
variable "synapse_sql_pool_sku" {
  description = "Synapse SQL Pool SKU"
  type        = string
  default     = "DW100c"
  
  validation {
    condition = contains([
      "DW100c", "DW200c", "DW300c", "DW400c", "DW500c", 
      "DW1000c", "DW1500c", "DW2000c", "DW2500c", "DW3000c"
    ], var.synapse_sql_pool_sku)
    error_message = "Synapse SQL Pool SKU must be a valid Data Warehouse compute size."
  }
}

variable "synapse_spark_node_size" {
  description = "Synapse Spark Pool node size"
  type        = string
  default     = "Medium"
  
  validation {
    condition = contains([
      "Small", "Medium", "Large", "XLarge", "XXLarge"
    ], var.synapse_spark_node_size)
    error_message = "Synapse Spark node size must be one of: Small, Medium, Large, XLarge, XXLarge."
  }
}

# Event Hub Configuration
variable "eventhub_sku" {
  description = "Event Hub namespace SKU"
  type        = string
  default     = "Standard"
  
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.eventhub_sku)
    error_message = "Event Hub SKU must be Basic, Standard, or Premium."
  }
}

variable "eventhub_capacity" {
  description = "Event Hub namespace capacity (throughput units)"
  type        = number
  default     = 2
  
  validation {
    condition     = var.eventhub_capacity >= 1 && var.eventhub_capacity <= 20
    error_message = "Event Hub capacity must be between 1 and 20."
  }
}

# Storage Configuration
variable "storage_account_replication" {
  description = "Storage account replication type"
  type        = string
  default     = "ZRS"
  
  validation {
    condition = contains([
      "LRS", "GRS", "RAGRS", "ZRS", "GZRS", "RAGZRS"
    ], var.storage_account_replication)
    error_message = "Storage account replication must be one of: LRS, GRS, RAGRS, ZRS, GZRS, RAGZRS."
  }
}

# AKS Configuration
variable "aks_node_count" {
  description = "AKS default node pool node count"
  type        = number
  default     = 3
  
  validation {
    condition     = var.aks_node_count >= 1 && var.aks_node_count <= 100
    error_message = "AKS node count must be between 1 and 100."
  }
}

variable "aks_vm_size" {
  description = "AKS node VM size"
  type        = string
  default     = "Standard_D8s_v3"
}

# Container Registry Configuration
variable "acr_sku" {
  description = "Azure Container Registry SKU"
  type        = string
  default     = "Premium"
  
  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.acr_sku)
    error_message = "ACR SKU must be Basic, Standard, or Premium."
  }
}

# Key Vault Configuration
variable "key_vault_sku" {
  description = "Key Vault SKU"
  type        = string
  default     = "standard"
  
  validation {
    condition     = contains(["standard", "premium"], var.key_vault_sku)
    error_message = "Key Vault SKU must be either 'standard' or 'premium'."
  }
}

# Network Configuration
variable "vnet_address_space" {
  description = "Virtual network address space"
  type        = list(string)
  default     = ["10.0.0.0/16"]
}

variable "data_subnet_address_prefix" {
  description = "Data subnet address prefix"
  type        = string
  default     = "10.0.1.0/24"
}

variable "compute_subnet_address_prefix" {
  description = "Compute subnet address prefix"
  type        = string
  default     = "10.0.2.0/24"
}

# Monitoring Configuration
variable "log_retention_days" {
  description = "Log Analytics retention in days"
  type        = number
  default     = 30
  
  validation {
    condition     = var.log_retention_days >= 30 && var.log_retention_days <= 730
    error_message = "Log retention days must be between 30 and 730."
  }
}

variable "notification_emails" {
  description = "List of email addresses for notifications"
  type        = list(string)
  default     = []
  
  validation {
    condition = alltrue([
      for email in var.notification_emails : can(regex("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$", email))
    ])
    error_message = "All notification emails must be valid email addresses."
  }
}

# Feature Flags
variable "enable_private_endpoints" {
  description = "Enable private endpoints for services"
  type        = bool
  default     = false
}

variable "enable_purview" {
  description = "Enable Azure Purview for data governance"
  type        = bool
  default     = true
}

variable "enable_ml_workspace" {
  description = "Enable Azure Machine Learning workspace"
  type        = bool
  default     = true
}

variable "enable_aks" {
  description = "Enable Azure Kubernetes Service"
  type        = bool
  default     = true
}

# Tagging
variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "Customer Data Integration Platform"
    Owner       = "Data Engineering Team"
    CostCenter  = "IT-DataPlatform"
    Environment = "prod"
  }
}

# Cost Management
variable "monthly_budget_limit" {
  description = "Monthly budget limit in USD"
  type        = number
  default     = 5000
  
  validation {
    condition     = var.monthly_budget_limit > 0
    error_message = "Monthly budget limit must be greater than 0."
  }
}

# Development Configuration
variable "deploy_sample_data" {
  description = "Deploy sample data for testing"
  type        = bool
  default     = false
}