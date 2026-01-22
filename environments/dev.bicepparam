// =============================================================================
// VM Fleet Commander - Development Environment Parameters
// =============================================================================
// Purpose: Cost-optimized settings for development and experimentation
// Usage:   az deployment sub create --location eastus --template-file main.bicep --parameters environments/dev.bicepparam
// =============================================================================

using '../main.bicep'

// -----------------------------------------------------------------------------
// Project Configuration
// -----------------------------------------------------------------------------

param projectName = 'vmfleet'
param environment = 'dev'
param location = 'eastus'

// -----------------------------------------------------------------------------
// Resource Tags
// -----------------------------------------------------------------------------

param tags = {
  Project: 'VM Fleet Commander'
  Environment: 'Development'
  ManagedBy: 'Bicep'
  CostCenter: 'Development'
}

// -----------------------------------------------------------------------------
// Network Configuration
// -----------------------------------------------------------------------------

param vnetAddressPrefix = '10.0.0.0/16'

param subnets = [
  {
    name: 'web'
    addressPrefix: '10.0.1.0/24'
  }
  {
    name: 'app'
    addressPrefix: '10.0.2.0/24'
  }
]

// -----------------------------------------------------------------------------
// Virtual Machine Configuration
// -----------------------------------------------------------------------------

param vmCount = 1

param vmSize = 'Standard_B1s'

param vmImage = {
  publisher: 'Canonical'
  offer: '0001-com-ubuntu-server-jammy'
  sku: '22_04-lts-gen2'
  version: 'latest'
}

param osDiskSizeGB = 30
param osDiskType = 'Standard_LRS'

// -----------------------------------------------------------------------------
// Authentication
// -----------------------------------------------------------------------------

param adminUsername = 'azureadmin'
// adminSshPublicKey - Provide via CLI: --parameters adminSshPublicKey="$(cat ~/.ssh/id_rsa.pub)"

// -----------------------------------------------------------------------------
// Feature Flags
// -----------------------------------------------------------------------------

param enablePublicIp = true
param enableBootDiagnostics = false
param enableAcceleratedNetworking = false
param enableDeleteLock = false
