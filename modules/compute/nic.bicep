// =============================================================================
// VM Fleet Commander - Network Interface Module
// =============================================================================
// Purpose: Deploy NIC with optional Public IP and NSG association
// Scope:   Resource Group (default)
// Pattern: Composition - combines subnet, public IP, and NSG
// =============================================================================

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Name of the Network Interface')
@minLength(1)
@maxLength(80)
param nicName string

@description('Azure region for the NIC')
param location string

@description('Resource ID of the subnet to attach the NIC')
param subnetId string

@description('Enable Public IP for this NIC')
param enablePublicIp bool = false

@description('Public IP name (required if enablePublicIp is true)')
param publicIpName string = ''

@description('Private IP allocation method')
@allowed([
  'Dynamic'
  'Static'
])
param privateIpAllocationMethod string = 'Dynamic'

@description('Static private IP address (required if privateIpAllocationMethod is Static)')
param privateIpAddress string = ''

@description('Resource ID of NSG to associate (optional)')
param nsgId string = ''

@description('Enable accelerated networking (requires compatible VM size)')
param enableAcceleratedNetworking bool = false

@description('Tags to apply to the NIC and Public IP')
param tags object = {}

// -----------------------------------------------------------------------------
// Resources - Public IP (Conditional)
// -----------------------------------------------------------------------------

resource publicIp 'Microsoft.Network/publicIPAddresses@2023-09-01' = if (enablePublicIp) {
  name: publicIpName
  location: location
  tags: tags
  sku: {
    name: 'Standard'
    tier: 'Regional'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
    publicIPAddressVersion: 'IPv4'
  }
}

// -----------------------------------------------------------------------------
// Resources - Network Interface
// -----------------------------------------------------------------------------

resource networkInterface 'Microsoft.Network/networkInterfaces@2023-09-01' = {
  name: nicName
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          primary: true
          privateIPAllocationMethod: privateIpAllocationMethod
          privateIPAddress: privateIpAllocationMethod == 'Static' ? privateIpAddress : null
          subnet: {
            id: subnetId
          }
          publicIPAddress: enablePublicIp ? {
            id: publicIp.id
          } : null
        }
      }
    ]
    networkSecurityGroup: !empty(nsgId) ? {
      id: nsgId
    } : null
    enableAcceleratedNetworking: enableAcceleratedNetworking
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

@description('The name of the Network Interface')
output name string = networkInterface.name

@description('The resource ID of the Network Interface')
output id string = networkInterface.id

@description('The private IP address of the NIC')
output privateIpAddress string = networkInterface.properties.ipConfigurations[0].properties.privateIPAddress

@description('The public IP address (empty if not enabled)')
output publicIpAddress string = enablePublicIp ? publicIp.properties.ipAddress : ''

@description('The public IP resource ID (empty if not enabled)')
output publicIpId string = enablePublicIp ? publicIp.id : ''
