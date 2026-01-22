// =============================================================================
// VM Fleet Commander - VM Fleet Module
// =============================================================================
// Purpose: Deploy multiple VMs using loops with configurable count
// Scope:   Resource Group (default)
// Pattern: Fleet Pattern - multiple resources from single definition
// =============================================================================

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Base name prefix for VMs (will append -001, -002, etc.)')
param vmNamePrefix string

@description('Azure region for all resources')
param location string

@description('Number of VMs to deploy')
@minValue(1)
@maxValue(100)
param vmCount int = 1

@description('Size of the Virtual Machines')
param vmSize string = 'Standard_B1s'

@description('Resource ID of the subnet for NICs')
param subnetId string

@description('Enable Public IP for VMs')
param enablePublicIp bool = false

@description('Base name prefix for Public IPs')
param publicIpNamePrefix string = ''

@description('Base name prefix for NICs')
param nicNamePrefix string

@description('Resource ID of NSG to associate with NICs (optional)')
param nsgId string = ''

@description('Enable accelerated networking')
param enableAcceleratedNetworking bool = false

@description('Admin username for VMs')
param adminUsername string = 'azureadmin'

@description('SSH public key for authentication')
@secure()
param adminSshPublicKey string

@description('VM image reference')
param imageReference object = {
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

@description('Enable boot diagnostics')
param enableBootDiagnostics bool = false

@description('Tags to apply to all resources')
param tags object = {}

@description('Number of VMs to deploy in parallel (batch size)')
@minValue(1)
@maxValue(100)
param batchSize int = 1

// -----------------------------------------------------------------------------
// Resources - Public IPs (Conditional, Looped)
// -----------------------------------------------------------------------------

@batchSize(batchSize)
resource publicIps 'Microsoft.Network/publicIPAddresses@2023-09-01' = [for i in range(0, vmCount): if (enablePublicIp) {
  name: '${publicIpNamePrefix}-${padLeft(string(i + 1), 3, '0')}'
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
}]

// -----------------------------------------------------------------------------
// Resources - Network Interfaces (Looped)
// -----------------------------------------------------------------------------

@batchSize(batchSize)
resource networkInterfaces 'Microsoft.Network/networkInterfaces@2023-09-01' = [for i in range(0, vmCount): {
  name: '${nicNamePrefix}-${padLeft(string(i + 1), 3, '0')}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          primary: true
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: subnetId
          }
          publicIPAddress: enablePublicIp ? {
            id: publicIps[i].id
          } : null
        }
      }
    ]
    networkSecurityGroup: !empty(nsgId) ? {
      id: nsgId
    } : null
    enableAcceleratedNetworking: enableAcceleratedNetworking
  }
}]

// -----------------------------------------------------------------------------
// Resources - Virtual Machines (Looped)
// -----------------------------------------------------------------------------

@batchSize(batchSize)
resource virtualMachines 'Microsoft.Compute/virtualMachines@2023-09-01' = [for i in range(0, vmCount): {
  name: '${vmNamePrefix}-${padLeft(string(i + 1), 3, '0')}'
  location: location
  tags: union(tags, {
    FleetIndex: string(i + 1)
    FleetSize: string(vmCount)
  })
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: '${vmNamePrefix}-${padLeft(string(i + 1), 3, '0')}'
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: adminSshPublicKey
            }
          ]
        }
        provisionVMAgent: true
      }
    }
    storageProfile: {
      imageReference: imageReference
      osDisk: {
        name: '${vmNamePrefix}-${padLeft(string(i + 1), 3, '0')}-osdisk'
        createOption: 'FromImage'
        diskSizeGB: osDiskSizeGB
        managedDisk: {
          storageAccountType: osDiskType
        }
        deleteOption: 'Delete'
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: networkInterfaces[i].id
          properties: {
            deleteOption: 'Delete'
          }
        }
      ]
    }
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: enableBootDiagnostics
      }
    }
  }
}]

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

@description('Array of deployed VM names')
output vmNames array = [for i in range(0, vmCount): virtualMachines[i].name]

@description('Array of deployed VM resource IDs')
output vmIds array = [for i in range(0, vmCount): virtualMachines[i].id]

@description('Array of private IP addresses')
output privateIpAddresses array = [for i in range(0, vmCount): networkInterfaces[i].properties.ipConfigurations[0].properties.privateIPAddress]

@description('Array of public IP addresses (empty strings if disabled)')
output publicIpAddresses array = [for i in range(0, vmCount): enablePublicIp ? publicIps[i].properties.ipAddress : '']

@description('Fleet summary object')
output fleetSummary object = {
  totalVMs: vmCount
  vmSize: vmSize
  adminUsername: adminUsername
  vmNames: [for i in range(0, vmCount): virtualMachines[i].name]
}
