// =====================================================
// Customer Data Integration Platform (CDIP)
// Main Bicep Template - Production-Ready Infrastructure
// =====================================================

@description('Environment name (dev, test, prod)')
@allowed(['dev', 'test', 'prod'])
param environment string = 'dev'

@description('Azure region for deployment')
param location string = resourceGroup().location

@description('Unique suffix for resource names')
param uniqueSuffix string = substring(uniqueString(resourceGroup().id), 0, 6)

@description('Administrator email for notifications')
param adminEmail string

@description('Enable private endpoints for production')
param enablePrivateEndpoints bool = false

@description('Enable managed virtual network')
param enableManagedVNet bool = true

@description('SQL Administrator username')
param sqlAdminUsername string = 'sqladmin'

@description('SQL Administrator password')
@secure()
param sqlAdminPassword string

@description('Tags to apply to all resources')
param tags object = {
  Environment: environment
  Project: 'CDIP'
  Owner: 'CustomerDataTeam'
  CostCenter: 'IT-CustomerAnalytics'
  Purpose: 'CustomerDataIntegration'
}

// =====================================================
// Variables
// =====================================================
var resourcePrefix = 'cdip-${environment}-${uniqueSuffix}'
var dataFactoryName = 'adf-${resourcePrefix}'
var synapseWorkspaceName = 'synapse-${resourcePrefix}'
var dataLakeAccountName = 'dl${replace(resourcePrefix, '-', '')}'
var cosmosDbAccountName = 'cosmos-${resourcePrefix}'
var keyVaultName = 'kv-${resourcePrefix}'
var logAnalyticsWorkspace = 'log-${resourcePrefix}'
var appInsightsName = 'ai-${resourcePrefix}'
var mlWorkspaceName = 'ml-${resourcePrefix}'
var containerRegistryName = 'cr${replace(resourcePrefix, '-', '')}'
var cognitiveServicesName = 'cog-${resourcePrefix}'
var eventHubNamespace = 'eh-${resourcePrefix}'
var purviewAccountName = 'purview-${resourcePrefix}'

// Environment-specific configurations
var environmentConfigs = {
  dev: {
    synapse: {
      sqlPoolSize: 'DW100c'
      sparkPoolSize: 'Small'
      sparkPoolNodes: { min: 3, max: 10 }
    }
    cosmosDb: {
      throughput: 4000
      consistency: 'Session'
    }
    eventHub: {
      throughputUnits: 2
      partitionCount: 4
    }
  }
  test: {
    synapse: {
      sqlPoolSize: 'DW200c'
      sparkPoolSize: 'Medium'
      sparkPoolNodes: { min: 3, max: 20 }
    }
    cosmosDb: {
      throughput: 8000
      consistency: 'Session'
    }
    eventHub: {
      throughputUnits: 5
      partitionCount: 8
    }
  }
  prod: {
    synapse: {
      sqlPoolSize: 'DW500c'
      sparkPoolSize: 'Large'
      sparkPoolNodes: { min: 5, max: 50 }
    }
    cosmosDb: {
      throughput: 20000
      consistency: 'BoundedStaleness'
    }
    eventHub: {
      throughputUnits: 20
      partitionCount: 32
    }
  }
}

var config = environmentConfigs[environment]

// =====================================================
// Key Vault
// =====================================================
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enabledForDeployment: true
    enabledForTemplateDeployment: true
    enabledForDiskEncryption: true
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    enablePurgeProtection: environment == 'prod'
    networkAcls: {
      defaultAction: enablePrivateEndpoints ? 'Deny' : 'Allow'
      bypass: 'AzureServices'
    }
  }
}

// Store sensitive configuration in Key Vault
resource sqlAdminPasswordSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'sql-admin-password'
  properties: {
    value: sqlAdminPassword
  }
}

resource cosmosDbKeySecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: keyVault
  name: 'cosmos-db-key'
  properties: {
    value: cosmosDbAccount.listKeys().primaryMasterKey
  }
}

// =====================================================
// Data Lake Storage Gen2
// =====================================================
resource dataLakeStorage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: dataLakeAccountName
  location: location
  tags: tags
  sku: {
    name: environment == 'prod' ? 'Standard_ZRS' : 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    isHnsEnabled: true // Hierarchical namespace for Data Lake Gen2
    accessTier: 'Hot'
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
    allowBlobPublicAccess: false
    allowSharedKeyAccess: true
    networkAcls: {
      defaultAction: enablePrivateEndpoints ? 'Deny' : 'Allow'
      bypass: 'AzureServices'
    }
    encryption: {
      services: {
        blob: {
          enabled: true
        }
        file: {
          enabled: true
        }
      }
      keySource: 'Microsoft.Storage'
    }
  }
}

// Customer data containers
resource blobServices 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: dataLakeStorage
  name: 'default'
}

resource dataLakeContainers 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = [for containerName in [
  'raw-customer-data'
  'processed-customer-data'
  'curated-customer-data'
  'customer-models'
  'customer-segments'
  'customer-journeys'
  'compliance-data'
  'synapse'
  'logs'
]: {
  parent: blobServices
  name: containerName
  properties: {
    publicAccess: 'None'
  }
}]

// =====================================================
// Cosmos DB for Real-time Customer Profiles
// =====================================================
resource cosmosDbAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = {
  name: cosmosDbAccountName
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  properties: {
    consistencyPolicy: {
      defaultConsistencyLevel: config.cosmosDb.consistency
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: environment == 'prod'
      }
    ]
    databaseAccountOfferType: 'Standard'
    enableAutomaticFailover: environment == 'prod'
    enableMultipleWriteLocations: environment == 'prod'
    capabilities: [
      {
        name: 'EnableServerless'
      }
    ]
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    networkAclBypass: 'AzureServices'
  }
}

// Customer profiles database
resource customerDatabase 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' = {
  parent: cosmosDbAccount
  name: 'CustomerProfiles'
  properties: {
    resource: {
      id: 'CustomerProfiles'
    }
  }
}

// Customer profiles container
resource customerProfilesContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: customerDatabase
  name: 'Profiles'
  properties: {
    resource: {
      id: 'Profiles'
      partitionKey: {
        paths: ['/customerId']
        kind: 'Hash'
      }
      indexingPolicy: {
        indexingMode: 'consistent'
        includedPaths: [
          {
            path: '/*'
          }
        ]
        excludedPaths: [
          {
            path: '/"_etag"/?'
          }
        ]
      }
    }
    options: {
      throughput: config.cosmosDb.throughput
    }
  }
}

// Customer interactions container
resource customerInteractionsContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: customerDatabase
  name: 'Interactions'
  properties: {
    resource: {
      id: 'Interactions'
      partitionKey: {
        paths: ['/customerId']
        kind: 'Hash'
      }
      defaultTtl: 2592000 // 30 days TTL for interactions
    }
    options: {
      throughput: config.cosmosDb.throughput
    }
  }
}

// =====================================================
// Event Hub for Real-time Data Streaming
// =====================================================
resource eventHubNamespaceResource 'Microsoft.EventHub/namespaces@2023-01-01-preview' = {
  name: eventHubNamespace
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Standard'
    capacity: config.eventHub.throughputUnits
  }
  properties: {
    minimumTlsVersion: '1.2'
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    disableLocalAuth: false
    zoneRedundant: environment == 'prod'
    isAutoInflateEnabled: true
    maximumThroughputUnits: config.eventHub.throughputUnits * 2
  }
}

// Customer events hub
resource customerEventsHub 'Microsoft.EventHub/namespaces/eventhubs@2023-01-01-preview' = {
  parent: eventHubNamespaceResource
  name: 'customer-events'
  properties: {
    messageRetentionInDays: environment == 'prod' ? 7 : 3
    partitionCount: config.eventHub.partitionCount
    status: 'Active'
  }
}

// Customer interactions hub
resource customerInteractionsHub 'Microsoft.EventHub/namespaces/eventhubs@2023-01-01-preview' = {
  parent: eventHubNamespaceResource
  name: 'customer-interactions'
  properties: {
    messageRetentionInDays: environment == 'prod' ? 7 : 3
    partitionCount: config.eventHub.partitionCount
    status: 'Active'
  }
}

// =====================================================
// Log Analytics Workspace
// =====================================================
resource logAnalytics 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: logAnalyticsWorkspace
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: environment == 'prod' ? 90 : 30
    features: {
      enableLogAccessUsingOnlyResourcePermissions: true
    }
    workspaceCapping: {
      dailyQuotaGb: environment == 'prod' ? 100 : 20
    }
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
  }
}

// =====================================================
// Application Insights
// =====================================================
resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: appInsightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: logAnalytics.id
    IngestionMode: 'LogAnalytics'
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
  }
}

// =====================================================
// Container Registry
// =====================================================
resource containerRegistry 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: containerRegistryName
  location: location
  tags: tags
  sku: {
    name: environment == 'prod' ? 'Premium' : 'Standard'
  }
  properties: {
    adminUserEnabled: true
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    networkRuleBypassOptions: 'AzureServices'
    zoneRedundancy: environment == 'prod' ? 'Enabled' : 'Disabled'
  }
}

// =====================================================
// Cognitive Services for Customer Analytics
// =====================================================
resource cognitiveServices 'Microsoft.CognitiveServices/accounts@2023-10-01-preview' = {
  name: cognitiveServicesName
  location: location
  tags: tags
  sku: {
    name: environment == 'prod' ? 'S0' : 'F0'
  }
  kind: 'CognitiveServices'
  properties: {
    apiProperties: {}
    customSubDomainName: cognitiveServicesName
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    networkAcls: {
      defaultAction: enablePrivateEndpoints ? 'Deny' : 'Allow'
    }
  }
}

// =====================================================
// Machine Learning Workspace
// =====================================================
resource mlWorkspace 'Microsoft.MachineLearningServices/workspaces@2023-10-01' = {
  name: mlWorkspaceName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    friendlyName: 'Customer Data ML Workspace'
    storageAccount: dataLakeStorage.id
    keyVault: keyVault.id
    applicationInsights: appInsights.id
    containerRegistry: containerRegistry.id
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    hbiWorkspace: environment == 'prod'
    managedNetwork: {
      isolationMode: enableManagedVNet ? 'AllowInternetOutbound' : 'Disabled'
    }
  }
}

// =====================================================
// Data Factory
// =====================================================
resource dataFactory 'Microsoft.DataFactory/factories@2018-06-01' = {
  name: dataFactoryName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    globalParameters: {
      environment: {
        type: 'string'
        value: environment
      }
      dataLakeUrl: {
        type: 'string'
        value: dataLakeStorage.properties.primaryEndpoints.dfs
      }
    }
  }
}

// =====================================================
// Synapse Analytics Workspace
// =====================================================
resource synapseWorkspace 'Microsoft.Synapse/workspaces@2021-06-01' = {
  name: synapseWorkspaceName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    defaultDataLakeStorage: {
      accountUrl: dataLakeStorage.properties.primaryEndpoints.dfs
      filesystem: 'synapse'
    }
    sqlAdministratorLogin: sqlAdminUsername
    sqlAdministratorLoginPassword: sqlAdminPassword
    managedVirtualNetwork: enableManagedVNet ? 'default' : ''
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    managedResourceGroupName: 'rg-${synapseWorkspaceName}-managed'
    connectivityEndpoints: {}
  }
}

// Synapse firewall rules
resource synapseFirewallAllowAll 'Microsoft.Synapse/workspaces/firewallRules@2021-06-01' = {
  parent: synapseWorkspace
  name: 'AllowAllWindowsAzureIps'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

resource synapseFirewallAllowClient 'Microsoft.Synapse/workspaces/firewallRules@2021-06-01' = if (!enablePrivateEndpoints) {
  parent: synapseWorkspace
  name: 'AllowAll'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '255.255.255.255'
  }
}

// Synapse SQL Pool for Customer Data Warehouse
resource synapseSqlPool 'Microsoft.Synapse/workspaces/sqlPools@2021-06-01' = {
  parent: synapseWorkspace
  name: 'CustomerDataWarehouse'
  location: location
  tags: tags
  sku: {
    name: config.synapse.sqlPoolSize
  }
  properties: {
    createMode: 'Default'
    collation: 'SQL_Latin1_General_CP1_CI_AS'
  }
}

// Synapse Spark Pool for Customer Analytics
resource synapseSparkPool 'Microsoft.Synapse/workspaces/bigDataPools@2021-06-01' = {
  parent: synapseWorkspace
  name: 'CustomerAnalytics'
  location: location
  tags: tags
  properties: {
    nodeCount: config.synapse.sparkPoolNodes.min
    nodeSizeFamily: 'MemoryOptimized'
    nodeSize: config.synapse.sparkPoolSize
    autoScale: {
      enabled: true
      minNodeCount: config.synapse.sparkPoolNodes.min
      maxNodeCount: config.synapse.sparkPoolNodes.max
    }
    autoPause: {
      enabled: environment != 'prod'
      delayInMinutes: environment == 'prod' ? 30 : 15
    }
    sparkVersion: '3.4'
    sessionLevelPackagesEnabled: true
    cacheSize: environment == 'prod' ? 100 : 50
  }
}

// =====================================================
// Azure Purview for Data Governance
// =====================================================
resource purviewAccount 'Microsoft.Purview/accounts@2021-12-01' = {
  name: purviewAccountName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    publicNetworkAccess: enablePrivateEndpoints ? 'Disabled' : 'Enabled'
    managedResourceGroupName: 'rg-${purviewAccountName}-managed'
  }
}

// =====================================================
// Role Assignments
// =====================================================

// Data Factory access to Data Lake
resource dataFactoryDataLakeRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(dataLakeStorage.id, dataFactory.id, 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
  scope: dataLakeStorage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe') // Storage Blob Data Contributor
    principalId: dataFactory.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Synapse workspace access to Data Lake
resource synapseDataLakeRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(dataLakeStorage.id, synapseWorkspace.id, 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
  scope: dataLakeStorage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe') // Storage Blob Data Contributor
    principalId: synapseWorkspace.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// ML workspace access to Data Lake
resource mlDataLakeRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(dataLakeStorage.id, mlWorkspace.id, 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
  scope: dataLakeStorage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe') // Storage Blob Data Contributor
    principalId: mlWorkspace.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// Purview access to Data Lake
resource purviewDataLakeRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(dataLakeStorage.id, purviewAccount.id, 'ba92f5b4-2d11-453d-a403-e96b0029c9fe')
  scope: dataLakeStorage
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'ba92f5b4-2d11-453d-a403-e96b0029c9fe') // Storage Blob Data Contributor
    principalId: purviewAccount.identity.principalId
    principalType: 'ServicePrincipal'
  }
}

// =====================================================
// Outputs
// =====================================================
output resourceGroupName string = resourceGroup().name
output dataFactoryName string = dataFactory.name
output synapseWorkspaceName string = synapseWorkspace.name
output synapseWorkspaceId string = synapseWorkspace.id
output dataLakeStorageAccountName string = dataLakeStorage.name
output dataLakeStorageAccountId string = dataLakeStorage.id
output cosmosDbAccountName string = cosmosDbAccount.name
output cosmosDbAccountId string = cosmosDbAccount.id
output sqlPoolName string = synapseSqlPool.name
output sparkPoolName string = synapseSparkPool.name
output keyVaultName string = keyVault.name
output mlWorkspaceName string = mlWorkspace.name
output containerRegistryName string = containerRegistry.name
output cognitiveServicesName string = cognitiveServices.name
output eventHubNamespace string = eventHubNamespaceResource.name
output purviewAccountName string = purviewAccount.name
output logAnalyticsWorkspaceName string = logAnalytics.name
output appInsightsName string = appInsights.name

output endpoints object = {
  synapseWeb: 'https://web.azuresynapse.net?workspace=%2Fsubscriptions%2F${subscription().subscriptionId}%2FresourceGroups%2F${resourceGroup().name}%2Fproviders%2FMicrosoft.Synapse%2Fworkspaces%2F${synapseWorkspace.name}'
  dataFactory: 'https://adf.azure.com/en/home?factory=%2Fsubscriptions%2F${subscription().subscriptionId}%2FresourceGroups%2F${resourceGroup().name}%2Fproviders%2FMicrosoft.DataFactory%2Ffactories%2F${dataFactory.name}'
  mlWorkspace: 'https://ml.azure.com/?workspace=%2Fsubscriptions%2F${subscription().subscriptionId}%2FresourceGroups%2F${resourceGroup().name}%2Fproviders%2FMicrosoft.MachineLearningServices%2Fworkspaces%2F${mlWorkspace.name}'
  purview: 'https://web.purview.azure.com/resource/${purviewAccount.id}'
  cosmosDb: cosmosDbAccount.properties.documentEndpoint
  dataLake: dataLakeStorage.properties.primaryEndpoints.dfs
}

output connectionStrings object = {
  dataLake: dataLakeStorage.properties.primaryEndpoints.dfs
  synapseSql: 'Server=tcp:${synapseWorkspace.name}.sql.azuresynapse.net,1433;Database=${synapseSqlPool.name};'
  synapseServerless: 'Server=tcp:${synapseWorkspace.name}-ondemand.sql.azuresynapse.net,1433;Database=master;'
  cosmosDb: 'AccountEndpoint=${cosmosDbAccount.properties.documentEndpoint};AccountKey=${cosmosDbAccount.listKeys().primaryMasterKey};'
  eventHub: eventHubNamespaceResource.listKeys().primaryConnectionString
  cognitiveServices: cognitiveServices.properties.endpoint
}