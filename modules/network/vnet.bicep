// =============================================================================
// VM Fleet Commander - Virtual Network Module
// =============================================================================
// Purpose: Deploy Azure Virtual Network with subnets
// Scope:   Resource Group (default)
// Usage:   Called from main.bicep after Resource Group is created
// =============================================================================

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Name of the Virtual Network')
@minLength(2)
@maxLength(64)
param vnetName string

@description('Azure region for the Virtual Network')
param location string

@description('Address prefix for the Virtual Network (CIDR notation)')
param addressPrefix string = '10.0.0.0/16'

@description('Array of subnet configurations')
param subnets array = []

@description('Custom DNS servers (empty = Azure DNS)')
param dnsServers array = []

@description('Tags to apply to the Virtual Network')
param tags object = {}

@description('Subnet name prefix from naming module')
param subnetNamePrefix string = 'snet'

// -----------------------------------------------------------------------------
// Resources
// -----------------------------------------------------------------------------

resource virtualNetwork 'Microsoft.Network/virtualNetworks@2023-09-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        addressPrefix
      ]
    }
    dhcpOptions: empty(dnsServers) ? null : {
      dnsServers: dnsServers
    }
    subnets: [for subnet in subnets: {
      name: '${subnetNamePrefix}-${subnet.name}'
      properties: {
        addressPrefix: subnet.addressPrefix
        privateEndpointNetworkPolicies: contains(subnet, 'privateEndpointNetworkPolicies')
          ? subnet.privateEndpointNetworkPolicies
          : 'Disabled'
        privateLinkServiceNetworkPolicies: contains(subnet, 'privateLinkServiceNetworkPolicies')
          ? subnet.privateLinkServiceNetworkPolicies
          : 'Enabled'
      }
    }]
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

@description('The name of the Virtual Network')
output name string = virtualNetwork.name

@description('The resource ID of the Virtual Network')
output id string = virtualNetwork.id

@description('The address prefix of the Virtual Network')
output addressPrefix string = virtualNetwork.properties.addressSpace.addressPrefixes[0]

@description('Array of subnet objects with name and ID')
output subnetsOutput array = [for (subnet, i) in subnets: {
  name: virtualNetwork.properties.subnets[i].name
  id: virtualNetwork.properties.subnets[i].id
  addressPrefix: virtualNetwork.properties.subnets[i].properties.addressPrefix
}]

@description('Object mapping subnet names to their IDs for easy lookup')
output subnetIds object = reduce(
  [for (subnet, i) in subnets: {
    '${subnet.name}': virtualNetwork.properties.subnets[i].id
  }],
  {},
  (cur, next) => union(cur, next)
)
