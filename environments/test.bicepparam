// =============================================================================
// VM Fleet Commander - Testing Environment Parameters
// =============================================================================
// Purpose: Moderate settings for QA and integration testing
// Usage:   az deployment sub create --location eastus --template-file main.bicep --parameters environments/test.bicepparam
// =============================================================================

using '../main.bicep'

// -----------------------------------------------------------------------------
// Project Configuration
// -----------------------------------------------------------------------------

param projectName = 'vmfleet'
param environment = 'test'
param location = 'eastus'

// -----------------------------------------------------------------------------
// Resource Tags
// -----------------------------------------------------------------------------

param tags = {
  Project: 'VM Fleet Commander'
  Environment: 'Testing'
  ManagedBy: 'Bicep'
  CostCenter: 'QA'
}

// -----------------------------------------------------------------------------
// Network Configuration
// -----------------------------------------------------------------------------

param vnetAddressPrefix = '10.1.0.0/16'

param subnets = [
  {
    name: 'web'
    addressPrefix: '10.1.1.0/24'
  }
  {
    name: 'app'
    addressPrefix: '10.1.2.0/24'
  }
  {
    name: 'data'
    addressPrefix: '10.1.3.0/24'
  }
]

// -----------------------------------------------------------------------------
// Virtual Machine Configuration
// -----------------------------------------------------------------------------

param vmCount = 2

param vmSize = 'Standard_B2s'

param vmImage = {
  publisher: 'Canonical'
  offer: '0001-com-ubuntu-server-jammy'
  sku: '22_04-lts-gen2'
  version: 'latest'
}

param osDiskSizeGB = 64
param osDiskType = 'StandardSSD_LRS'

// -----------------------------------------------------------------------------
// Authentication
// -----------------------------------------------------------------------------

param adminUsername = 'azureadmin'
// adminSshPublicKey - Provide via CLI: --parameters adminSshPublicKey="$(cat ~/.ssh/id_rsa.pub)"

// -----------------------------------------------------------------------------
// Feature Flags
// -----------------------------------------------------------------------------

param enablePublicIp = true
param enableBootDiagnostics = true
param enableAcceleratedNetworking = false
param enableDeleteLock = false
