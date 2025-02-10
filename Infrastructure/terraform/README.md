# Customer Data Integration Platform (CDIP) - Terraform Infrastructure

This Terraform configuration deploys a comprehensive Customer Data Integration Platform on Azure, designed to handle large-scale customer data processing and analytics.

## Architecture Overview

The platform includes:
- **Azure Synapse Analytics** - Data warehousing and analytics
- **Azure Data Factory** - Data integration and ETL pipelines
- **Azure Data Lake Storage Gen2** - Scalable data storage
- **Azure Event Hubs** - Real-time data streaming
- **Azure Machine Learning** - ML model development and deployment
- **Azure Purview** - Data governance and cataloging
- **Azure Kubernetes Service** - Container orchestration
- **Azure Container Registry** - Container image management
- **Azure Key Vault** - Secrets and key management
- **Azure Application Insights** - Application monitoring

## Prerequisites

1. **Azure CLI** installed and configured
2. **Terraform** >= 1.0 installed
3. **Azure subscription** with appropriate permissions
4. **Resource Group** created (or Terraform will create it)

## Quick Start

### 1. Clone and Navigate
```bash
git clone <repository-url>
cd "Customer Data Integration Platform (CDIP)/infrastructure/terraform"
```

### 2. Configure Variables
```bash
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your specific values
```

### 3. Initialize Terraform
```bash
terraform init
```

### 4. Plan Deployment
```bash
terraform plan
```

### 5. Deploy Infrastructure
```bash
terraform apply
```

## Configuration

### Required Variables

Edit `terraform.tfvars` with your specific values:

```hcl
# Environment Configuration
environment = "prod"
location    = "East US"
project_name = "your-project-name"

# SQL Configuration
sql_admin_username = "sqladmin"
sql_admin_password = "YourSecurePassword123!"

# Monitoring
notification_emails = ["admin@company.com"]

# Feature Flags
enable_purview = true
enable_ml_workspace = true
enable_aks = true
```

### Optional Customizations

- **Sizing**: Adjust `customer_count` and `daily_data_volume_tb` for proper resource sizing
- **Performance**: Modify `synapse_sql_pool_sku` and `synapse_spark_node_size` based on workload
- **Security**: Enable `enable_private_endpoints` for production environments
- **Cost**: Adjust SKUs and node counts to optimize costs

## Outputs

After deployment, Terraform provides:
- **Connection strings** for all services
- **Service endpoints** and URLs
- **Resource identifiers** for integration
- **Quick start guide** with next steps

## Post-Deployment Steps

1. **Access Synapse Studio**: Use the provided URL to access Synapse Studio
2. **Configure Data Sources**: Set up linked services in Data Factory
3. **Upload Sample Data**: Use the Data Lake storage endpoints
4. **Set up Monitoring**: Configure alerts and dashboards
5. **Deploy Applications**: Use AKS for containerized applications

## Security Considerations

- **Key Vault**: All secrets are stored in Azure Key Vault
- **Managed Identities**: Services use managed identities for authentication
- **Network Security**: Configure private endpoints for production
- **RBAC**: Implement proper role-based access control

## Cost Optimization

- **Auto-pause**: Synapse Spark pools auto-pause when idle
- **Storage Tiers**: Data Lake uses appropriate storage tiers
- **Scaling**: Resources scale based on demand
- **Budget Alerts**: Cost monitoring and alerts configured

## Monitoring and Logging

- **Application Insights**: Application performance monitoring
- **Log Analytics**: Centralized logging and analytics
- **Diagnostic Settings**: Comprehensive resource diagnostics
- **Alerts**: Proactive monitoring and alerting

## Disaster Recovery

- **Geo-redundant Storage**: Data replicated across regions
- **Backup Policies**: Automated backup and retention
- **High Availability**: Zone-redundant deployments where available

## Troubleshooting

### Common Issues

1. **Permission Errors**: Ensure proper Azure RBAC permissions
2. **Naming Conflicts**: Resource names must be globally unique
3. **Quota Limits**: Check Azure subscription quotas
4. **Network Connectivity**: Verify firewall and network settings

### Support

- **Documentation**: [Azure Synapse Documentation](https://docs.microsoft.com/en-us/azure/synapse-analytics/)
- **Issues**: Create issues in the project repository
- **Community**: Azure community forums and Stack Overflow

## Clean Up

To destroy the infrastructure:

```bash
terraform destroy
```

**Warning**: This will permanently delete all resources and data.

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.