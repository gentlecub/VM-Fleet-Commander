// =============================================================================
// VM Fleet Commander - Network Security Group Module
// =============================================================================
// Purpose: Deploy NSG with configurable security rules
// Scope:   Resource Group (default)
// Pattern: Defense in Depth - explicit allow rules, implicit deny
// =============================================================================

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Name of the Network Security Group')
@minLength(1)
@maxLength(80)
param nsgName string

@description('Azure region for the NSG')
param location string

@description('Security rules to apply to the NSG')
param securityRules array = []

@description('Tags to apply to the NSG')
param tags object = {}

// -----------------------------------------------------------------------------
// Resources
// -----------------------------------------------------------------------------

resource networkSecurityGroup 'Microsoft.Network/networkSecurityGroups@2023-09-01' = {
  name: nsgName
  location: location
  tags: tags
  properties: {
    securityRules: [for rule in securityRules: {
      name: rule.name
      properties: {
        priority: rule.priority
        direction: rule.direction
        access: rule.access
        protocol: rule.protocol
        sourcePortRange: contains(rule, 'sourcePortRange') ? rule.sourcePortRange : '*'
        destinationPortRange: contains(rule, 'destinationPortRange') ? rule.destinationPortRange : null
        destinationPortRanges: contains(rule, 'destinationPortRanges') ? rule.destinationPortRanges : null
        sourceAddressPrefix: contains(rule, 'sourceAddressPrefix') ? rule.sourceAddressPrefix : null
        sourceAddressPrefixes: contains(rule, 'sourceAddressPrefixes') ? rule.sourceAddressPrefixes : null
        destinationAddressPrefix: contains(rule, 'destinationAddressPrefix') ? rule.destinationAddressPrefix : '*'
        destinationAddressPrefixes: contains(rule, 'destinationAddressPrefixes') ? rule.destinationAddressPrefixes : null
        description: contains(rule, 'description') ? rule.description : ''
      }
    }]
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

@description('The name of the Network Security Group')
output name string = networkSecurityGroup.name

@description('The resource ID of the Network Security Group')
output id string = networkSecurityGroup.id
