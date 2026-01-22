// =============================================================================
// VM Fleet Commander - Production Environment Parameters
// =============================================================================
// Purpose: Production-grade settings for live workloads
// Usage:   az deployment sub create --location eastus --template-file main.bicep --parameters environments/prod.bicepparam
// =============================================================================

using '../main.bicep'

// -----------------------------------------------------------------------------
// Project Configuration
// -----------------------------------------------------------------------------

param projectName = 'vmfleet'
param environment = 'prod'
param location = 'eastus'

// -----------------------------------------------------------------------------
// Resource Tags
// -----------------------------------------------------------------------------

param tags = {
  Project: 'VM Fleet Commander'
  Environment: 'Production'
  ManagedBy: 'Bicep'
  CostCenter: 'Production'
  Criticality: 'High'
  DataClassification: 'Internal'
}

// -----------------------------------------------------------------------------
// Network Configuration
// -----------------------------------------------------------------------------

param vnetAddressPrefix = '10.2.0.0/16'

param subnets = [
  {
    name: 'web'
    addressPrefix: '10.2.1.0/24'
  }
  {
    name: 'app'
    addressPrefix: '10.2.2.0/24'
  }
  {
    name: 'data'
    addressPrefix: '10.2.3.0/24'
  }
  {
    name: 'mgmt'
    addressPrefix: '10.2.10.0/24'
  }
]

// -----------------------------------------------------------------------------
// Virtual Machine Configuration
// -----------------------------------------------------------------------------

param vmCount = 3

param vmSize = 'Standard_D2s_v3'

param vmImage = {
  publisher: 'Canonical'
  offer: '0001-com-ubuntu-server-jammy'
  sku: '22_04-lts-gen2'
  version: 'latest'
}

param osDiskSizeGB = 128
param osDiskType = 'Premium_LRS'

// -----------------------------------------------------------------------------
// Authentication
// -----------------------------------------------------------------------------

param adminUsername = 'azureadmin'
// adminSshPublicKey - Provide via CLI: --parameters adminSshPublicKey="$(cat ~/.ssh/id_rsa.pub)"

// -----------------------------------------------------------------------------
// Feature Flags
// -----------------------------------------------------------------------------

param enablePublicIp = false              // Production VMs should use Bastion
param enableBootDiagnostics = true
param enableAcceleratedNetworking = true  // Supported on D2s_v3
param enableDeleteLock = true             // Protect production RG
