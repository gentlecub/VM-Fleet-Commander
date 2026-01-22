// =============================================================================
// VM Fleet Commander - Linux Virtual Machine Module
// =============================================================================
// Purpose: Deploy Linux VM with SSH authentication and managed disks
// Scope:   Resource Group (default)
// Pattern: Compute Abstraction - encapsulates VM complexity
// =============================================================================

// -----------------------------------------------------------------------------
// Parameters
// -----------------------------------------------------------------------------

@description('Name of the Virtual Machine')
@minLength(1)
@maxLength(64)
param vmName string

@description('Azure region for the VM')
param location string

@description('Size of the Virtual Machine')
param vmSize string = 'Standard_B1s'

@description('Resource ID of the Network Interface')
param nicId string

@description('Admin username for the VM')
@minLength(1)
@maxLength(64)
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
@minValue(30)
@maxValue(4095)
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

@description('Cloud-init custom data (base64 encoded)')
param customData string = ''

@description('Tags to apply to the VM')
param tags object = {}

// -----------------------------------------------------------------------------
// Variables
// -----------------------------------------------------------------------------

var osDiskName = '${vmName}-osdisk'

// -----------------------------------------------------------------------------
// Resources - Virtual Machine
// -----------------------------------------------------------------------------

resource virtualMachine 'Microsoft.Compute/virtualMachines@2023-09-01' = {
  name: vmName
  location: location
  tags: tags
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: vmName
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
      customData: !empty(customData) ? customData : null
    }
    storageProfile: {
      imageReference: imageReference
      osDisk: {
        name: osDiskName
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
          id: nicId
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
}

// -----------------------------------------------------------------------------
// Outputs
// -----------------------------------------------------------------------------

@description('The name of the Virtual Machine')
output name string = virtualMachine.name

@description('The resource ID of the Virtual Machine')
output id string = virtualMachine.id

@description('The VM computer name')
output computerName string = virtualMachine.properties.osProfile.computerName

@description('The admin username')
output adminUsername string = adminUsername
