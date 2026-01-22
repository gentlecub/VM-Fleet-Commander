// =============================================================================
// VM Fleet Commander - Naming Convention Module
// =============================================================================
// Purpose: Generate consistent, compliant resource names following
//          Cloud Adoption Framework naming conventions
// Pattern: {type}-{project}-{env}-{region}-{instance}
// =============================================================================

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Project or workload name (lowercase, no spaces)')
@minLength(2)
@maxLength(10)
param projectName string

@description('Environment identifier')
@allowed([
  'dev'
  'test'
  'prod'
])
param environment string

@description('Azure region for deployment')
param location string

@description('Optional instance number for multiple resources')
@minValue(1)
@maxValue(999)
param instance int = 1

// -----------------------------------------------------------------------------
// Variables - Region Abbreviations
// -----------------------------------------------------------------------------

var regionAbbreviations = {
  eastus: 'eus'
  eastus2: 'eus2'
  westus: 'wus'
  westus2: 'wus2'
  westus3: 'wus3'
  centralus: 'cus'
  northcentralus: 'ncus'
  southcentralus: 'scus'
  westcentralus: 'wcus'
  canadacentral: 'cac'
  canadaeast: 'cae'
  brazilsouth: 'brs'
  northeurope: 'neu'
  westeurope: 'weu'
  uksouth: 'uks'
  ukwest: 'ukw'
  francecentral: 'frc'
  francesouth: 'frs'
  germanywestcentral: 'gwc'
  switzerlandnorth: 'szn'
  norwayeast: 'noe'
  swedencentral: 'swc'
  eastasia: 'ea'
  southeastasia: 'sea'
  japaneast: 'jpe'
  japanwest: 'jpw'
  australiaeast: 'aue'
  australiasoutheast: 'ause'
  centralindia: 'cin'
  southindia: 'sin'
  koreacentral: 'krc'
  koreasouth: 'krs'
  uaenorth: 'uan'
  southafricanorth: 'san'
}

// Get region abbreviation (fallback to first 4 chars if not mapped)
var regionShort = contains(regionAbbreviations,toLower(location))
  ? regionAbbreviations[location]
  : substring(location, 0, min(length(location), 4))

// Format instance number with leading zeros (001, 002, etc.)
var instanceFormatted = padLeft(string(instance), 3, '0')

// -----------------------------------------------------------------------------
// Variables - Resource Type Abbreviations (Cloud Adoption Framework)
// -----------------------------------------------------------------------------

var resourceAbbreviations = {
  resourceGroup: 'rg'
  virtualNetwork: 'vnet'
  subnet: 'snet'
  networkSecurityGroup: 'nsg'
  networkInterface: 'nic'
  publicIp: 'pip'
  virtualMachine: 'vm'
  managedDisk: 'disk'
  storageAccount: 'st'
  keyVault: 'kv'
  loadBalancer: 'lb'
  applicationGateway: 'agw'
}

// -----------------------------------------------------------------------------
// Variables - Generated Names
// -----------------------------------------------------------------------------

// Base naming pattern: {type}-{project}-{env}-{region}
var baseName = '${projectName}-${environment}-${regionShort}'

// Full naming pattern with instance: {type}-{project}-{env}-{region}-{instance}
var baseNameWithInstance = '${baseName}-${instanceFormatted}'

// -----------------------------------------------------------------------------
// Outputs - Resource Names
// -----------------------------------------------------------------------------

@description('Generated Resource Group name')
output resourceGroupName string = '${resourceAbbreviations.resourceGroup}-${baseNameWithInstance}'

@description('Generated Virtual Network name')
output virtualNetworkName string = '${resourceAbbreviations.virtualNetwork}-${baseNameWithInstance}'

@description('Generated Subnet name prefix (append purpose: -web, -app, -data)')
output subnetNamePrefix string = '${resourceAbbreviations.subnet}-${baseName}'

@description('Generated NSG name prefix (append purpose: -web, -app, -data)')
output nsgNamePrefix string = '${resourceAbbreviations.networkSecurityGroup}-${baseName}'

@description('Generated NIC name prefix (append VM number)')
output nicNamePrefix string = '${resourceAbbreviations.networkInterface}-${baseName}'

@description('Generated Public IP name prefix (append VM number)')
output publicIpNamePrefix string = '${resourceAbbreviations.publicIp}-${baseName}'

@description('Generated VM name prefix (append VM number)')
output vmNamePrefix string = '${resourceAbbreviations.virtualMachine}-${baseName}'

@description('Generated Managed Disk name prefix')
output diskNamePrefix string = '${resourceAbbreviations.managedDisk}-${baseName}'

// -----------------------------------------------------------------------------
// Outputs - Naming Components (for custom naming in other modules)
// -----------------------------------------------------------------------------

@description('Project name (sanitized)')
output project string = projectName

@description('Environment identifier')
output env string = environment

@description('Region abbreviation')
output region string = regionShort

@description('Formatted instance number')
output instanceNumber string = instanceFormatted

@description('Resource type abbreviations object')
output abbreviations object = resourceAbbreviations
