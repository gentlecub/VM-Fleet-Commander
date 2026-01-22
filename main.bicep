// =============================================================================
// VM Fleet Commander - Main Orchestration
// =============================================================================
// Purpose: Single entry point that composes all modules
// Scope:   Subscription (creates RG, then deploys resources into it)
// Usage:   az deployment sub create --location <region> --template-file main.bicep
// =============================================================================

targetScope = 'subscription'

// -----------------------------------------------------------------------------
// Parameters - Project Configuration
// -----------------------------------------------------------------------------

@description('Project name for resource naming')
@minLength(2)
@maxLength(10)
param projectName string

@description('Environment (dev, test, prod)')
@allowed([
  'dev'
  'test'
  'prod'
])
param environment string

@description('Azure region for all resources')
param location string

// -----------------------------------------------------------------------------
// Parameters - Tags
// -----------------------------------------------------------------------------

@description('Tags to apply to all resources')
param tags object = {}

// -----------------------------------------------------------------------------
// Parameters - Network Configuration
// -----------------------------------------------------------------------------

@description('Address prefix for the Virtual Network')
param vnetAddressPrefix string = '10.0.0.0/16'

@description('Subnet configurations')
param subnets array = [
  {
    name: 'web'
    addressPrefix: '10.0.1.0/24'
  }
]

// -----------------------------------------------------------------------------
// Parameters - VM Configuration
// -----------------------------------------------------------------------------

@description('Number of VMs to deploy')
@minValue(1)
@maxValue(100)
param vmCount int = 1

@description('VM size')
param vmSize string = 'Standard_B1s'

@description('VM image reference')
param vmImage object = {
  publisher: 'Canonical'
  offer: '0001-com-ubuntu-server-jammy'
  sku: '22_04-lts-gen2'
  version: 'latest'
}

@description('OS disk size in GB')
param osDiskSizeGB int = 30

@description('OS disk storage type')
@allowed([
  'Standard_LRS'
  'StandardSSD_LRS'
  'Premium_LRS'
])
param osDiskType string = 'Standard_LRS'

// -----------------------------------------------------------------------------
// Parameters - Authentication
// -----------------------------------------------------------------------------

@description('Admin username for VMs')
param adminUsername string = 'azureadmin'

@description('SSH public key for VM authentication')
@secure()
param adminSshPublicKey string

// -----------------------------------------------------------------------------
// Parameters - Feature Flags
// -----------------------------------------------------------------------------

@description('Enable Public IP for VMs')
param enablePublicIp bool = true

@description('Enable boot diagnostics')
param enableBootDiagnostics bool = false

@description('Enable accelerated networking (requires compatible VM size)')
param enableAcceleratedNetworking bool = false

@description('Enable delete lock on Resource Group (recommended for prod)')
param enableDeleteLock bool = false

// -----------------------------------------------------------------------------
// Module 1: Naming Convention
// -----------------------------------------------------------------------------

module naming 'modules/naming/naming.bicep' = {
  name: 'naming-deployment'
  params: {
    projectName: projectName
    environment: environment
    location: location
  }
}

// -----------------------------------------------------------------------------
// Module 2: Resource Group (Subscription Scope)
// -----------------------------------------------------------------------------

module rg 'modules/resource-group/resource-group.bicep' = {
  name: 'rg-deployment'
  params: {
    resourceGroupName: naming.outputs.resourceGroupName
    location: location
    tags: tags
    enableDeleteLock: enableDeleteLock
  }
}

// -----------------------------------------------------------------------------
// Module 3: Virtual Network + Subnets (Resource Group Scope)
// -----------------------------------------------------------------------------

module vnet 'modules/network/vnet.bicep' = {
  name: 'vnet-deployment'
  scope: resourceGroup(naming.outputs.resourceGroupName)
  dependsOn: [rg]
  params: {
    vnetName: naming.outputs.virtualNetworkName
    location: location
    addressPrefix: vnetAddressPrefix
    subnets: subnets
    subnetNamePrefix: naming.outputs.subnetNamePrefix
    tags: tags
  }
}

// -----------------------------------------------------------------------------
// Module 4: Network Security Group (Resource Group Scope)
// -----------------------------------------------------------------------------

// Security rules for web tier
var webSecurityRules = [
  {
    name: 'Allow-SSH-Inbound'
    priority: 100
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '22'
    sourceAddressPrefix: '*'
    destinationAddressPrefix: '*'
    description: 'Allow SSH access - restrict sourceAddressPrefix in production'
  }
  {
    name: 'Allow-HTTP-Inbound'
    priority: 200
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '80'
    sourceAddressPrefix: 'Internet'
    destinationAddressPrefix: '*'
    description: 'Allow HTTP from Internet'
  }
  {
    name: 'Allow-HTTPS-Inbound'
    priority: 210
    direction: 'Inbound'
    access: 'Allow'
    protocol: 'Tcp'
    sourcePortRange: '*'
    destinationPortRange: '443'
    sourceAddressPrefix: 'Internet'
    destinationAddressPrefix: '*'
    description: 'Allow HTTPS from Internet'
  }
]

module nsg 'modules/security/nsg.bicep' = {
  name: 'nsg-deployment'
  scope: resourceGroup(naming.outputs.resourceGroupName)
  dependsOn: [rg]
  params: {
    nsgName: '${naming.outputs.nsgNamePrefix}-web'
    location: location
    securityRules: webSecurityRules
    tags: tags
  }
}

// -----------------------------------------------------------------------------
// Module 5: VM Fleet (Resource Group Scope)
// -----------------------------------------------------------------------------

module fleet 'modules/compute/vm-fleet.bicep' = {
  name: 'fleet-deployment'
  scope: resourceGroup(naming.outputs.resourceGroupName)
  dependsOn: [vnet, nsg]
  params: {
    vmNamePrefix: naming.outputs.vmNamePrefix
    nicNamePrefix: naming.outputs.nicNamePrefix
    publicIpNamePrefix: naming.outputs.publicIpNamePrefix
    location: location
    vmCount: vmCount
    vmSize: vmSize
    subnetId: vnet.outputs.subnetIds[subnets[0].name]
    nsgId: nsg.outputs.id
    enablePublicIp: enablePublicIp
    enableAcceleratedNetworking: enableAcceleratedNetworking
    adminUsername: adminUsername
    adminSshPublicKey: adminSshPublicKey
    imageReference: vmImage
    osDiskSizeGB: osDiskSizeGB
    osDiskType: osDiskType
    enableBootDiagnostics: enableBootDiagnostics
    batchSize: vmCount > 5 ? 5 : vmCount
    tags: tags
  }
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

@description('Resource Group name')
output resourceGroupName string = rg.outputs.name

@description('Virtual Network name')
output vnetName string = vnet.outputs.name

@description('NSG name')
output nsgName string = nsg.outputs.name

@description('Deployed VM names')
output vmNames array = fleet.outputs.vmNames

@description('Private IP addresses')
output privateIpAddresses array = fleet.outputs.privateIpAddresses

@description('Public IP addresses (empty if disabled)')
output publicIpAddresses array = fleet.outputs.publicIpAddresses

@description('SSH connection commands')
output sshCommands array = [for (ip, i) in fleet.outputs.publicIpAddresses: enablePublicIp && !empty(ip) ? 'ssh ${adminUsername}@${ip}' : 'No public IP - use Bastion']

@description('Fleet summary')
output fleetSummary object = fleet.outputs.fleetSummary
