// =============================================================================
// VM Fleet Commander - Resource Group Module
// =============================================================================
// Purpose: Deploy Azure Resource Group at subscription scope
// Scope:   Subscription-level deployment (targetScope = 'subscription')
// Usage:   Called from main.bicep to create the container for all resources
// =============================================================================

targetScope = 'subscription'

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Name of the Resource Group')
@minLength(1)
@maxLength(90)
param resourceGroupName string

@description('Azure region for the Resource Group')
param location string

@description('Tags to apply to the Resource Group')
param tags object = {}

@description('Enable delete lock for production protection')
param enableDeleteLock bool = false

// -----------------------------------------------------------------------------
// Resources
// -----------------------------------------------------------------------------

resource resourceGroup 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: resourceGroupName
  location: location
  tags: union(tags, {
    CreatedBy: 'VM Fleet Commander'
    CreatedDate: utcNow('yyyy-MM-dd')
  })
}

// Optional: Delete lock for production environments
resource deleteLock 'Microsoft.Authorization/locks@2020-05-01' = if (enableDeleteLock) {
  name: '${resourceGroupName}-delete-lock'
  scope: resourceGroup
  properties: {
    level: 'CanNotDelete'
    notes: 'Protected Resource Group - Cannot be deleted without removing this lock first'
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

@description('The name of the created Resource Group')
output name string = resourceGroup.name

@description('The ID of the created Resource Group')
output id string = resourceGroup.id

@description('The location of the created Resource Group')
output location string = resourceGroup.location
