// =============================================================================
// VM Fleet Commander - Predefined NSG Security Rules
// =============================================================================
// Purpose: Provide reusable security rule definitions
// Usage:   Import and use in parameter files or main.bicep
// =============================================================================

// -----------------------------------------------------------------------------
// Web Tier Rules (HTTP/HTTPS from Internet)
// -----------------------------------------------------------------------------

@description('Security rules for web tier subnets')
output webTierRules array = [
  {
    name: 'Allow-HTTP-Inbound'
    priority: 100
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '80'
    sourceAddressPrefix: 'Internet'
    destinationAddressPrefix: '*'
    description: 'Allow HTTP traffic from Internet'
  }
  {
    name: 'Allow-HTTPS-Inbound'
    priority: 110
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '443'
    sourceAddressPrefix: 'Internet'
    destinationAddressPrefix: '*'
    description: 'Allow HTTPS traffic from Internet'
  }
]

// -----------------------------------------------------------------------------
// App Tier Rules (Internal only)
// -----------------------------------------------------------------------------

@description('Security rules for app tier subnets')
output appTierRules array = [
  {
    name: 'Allow-Web-To-App'
    priority: 100
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '8080'
    sourceAddressPrefix: 'VirtualNetwork'
    destinationAddressPrefix: '*'
    description: 'Allow traffic from web tier'
  }
  {
    name: 'Deny-Internet-Inbound'
    priority: 4000
    direction: 'Inbound'
    access: 'Deny'
    protocol: '*'
    sourcePortRange: '*'
    destinationPortRange: '*'
    sourceAddressPrefix: 'Internet'
    destinationAddressPrefix: '*'
    description: 'Deny all Internet inbound traffic'
  }
]

// -----------------------------------------------------------------------------
// Management Rules (SSH/RDP)
// -----------------------------------------------------------------------------

@description('SSH access rule - use with specific source IP')
output sshRule array = [
  {
    name: 'Allow-SSH-Inbound'
    priority: 200
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '22'
    sourceAddressPrefix: '*'  // Override with specific IP in production!
    destinationAddressPrefix: '*'
    description: 'Allow SSH access - restrict source IP in production'
  }
]

// -----------------------------------------------------------------------------
// Bastion Rules (Azure Bastion Service)
// -----------------------------------------------------------------------------

@description('Rules for Azure Bastion subnet')
output bastionRules array = [
  {
    name: 'Allow-Https-Inbound'
    priority: 100
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '443'
    sourceAddressPrefix: 'Internet'
    destinationAddressPrefix: '*'
    description: 'Allow HTTPS inbound for Bastion'
  }
  {
    name: 'Allow-GatewayManager-Inbound'
    priority: 110
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '443'
    sourceAddressPrefix: 'GatewayManager'
    destinationAddressPrefix: '*'
    description: 'Allow Gateway Manager'
  }
  {
    name: 'Allow-AzureLoadBalancer-Inbound'
    priority: 120
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '443'
    sourceAddressPrefix: 'AzureLoadBalancer'
    destinationAddressPrefix: '*'
    description: 'Allow Azure Load Balancer'
  }
  {
    name: 'Allow-SSH-RDP-Outbound'
    priority: 100
    direction: 'Outbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRanges: ['22', '3389']
    sourceAddressPrefix: '*'
    destinationAddressPrefix: 'VirtualNetwork'
    description: 'Allow SSH and RDP to VNet'
  }
  {
    name: 'Allow-AzureCloud-Outbound'
    priority: 110
    direction: 'Outbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '443'
    sourceAddressPrefix: '*'
    destinationAddressPrefix: 'AzureCloud'
    description: 'Allow outbound to Azure Cloud'
  }
]

// -----------------------------------------------------------------------------
// Common Service Tags Reference
// -----------------------------------------------------------------------------
// Internet        - All public IP addresses
// VirtualNetwork  - VNet address space + peered VNets
// AzureCloud      - All Azure datacenter IPs
// AzureLoadBalancer - Azure infrastructure load balancer
// GatewayManager  - Azure Gateway Manager service
// Storage         - Azure Storage service
// Sql             - Azure SQL Database service
// AzureMonitor    - Azure Monitor service
// -----------------------------------------------------------------------------
