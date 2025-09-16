param location string = resourceGroup().location
param identityId string  // Pass from Step 1
param galleryName string = 'avd_gallery_lab'
param imageDefName string = 'avd-golden-lab'
param imageTemplateName string = 'avd-image-template-lab1'

resource imageTemplate 'Microsoft.VirtualMachineImages/imageTemplates@2023-07-01' = {
  name: imageTemplateName
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${identityId}': {}
    }
  }
  properties: {
    source: {
      type: 'PlatformImage'
      publisher: 'MicrosoftWindowsDesktop'
      offer: 'windows-11'
      sku: 'win11-22h2-avd'
      //'win11-23h2-avd-m365'
      version: 'latest'
    }
    customize: [
      {
        type: 'PowerShell'
        name: 'InstallChocolateyAndApps'
        inline: [
          'Set-ExecutionPolicy Bypass -Scope Process -Force;'
          '[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072;'
          'iex ((New-Object System.Net.WebClient).DownloadString(\'https://community.chocolatey.org/install.ps1\'))'
          'choco install -y notepadplusplus --force'
        ]
        runElevated: true
        runAsSystem: true
      }
      {
        type: 'WindowsRestart'
        restartCheckCommand: 'echo Azure-Image-Builder-Restarted-the-VM >> c:\\buildArtifacts\\azureImageBuilder.txt'
        restartTimeout: '5m'
      }
    ]
    distribute: [
      {
        type: 'SharedImage'
        galleryImageId: resourceId('Microsoft.Compute/galleries/images', galleryName, imageDefName)
        runOutputName: 'avdImageOutput'
        artifactTags: {
          createdBy: 'ImageBuilder'
        }
        replicationRegions: [location]
      }
    ]
  }
}
