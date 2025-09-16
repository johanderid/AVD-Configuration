@description('Sample template to build a Windows 11 multi-session golden image with applications and AVD optimizations using Azure Image Builder.')
param location string = resourceGroup().location
param identityId string
param galleryName string = '<GalleryName>' // Replace with Azure Compute Gallery name
param imageDefName string = '<ImageDefinitionName>' // Replace with image definition name
param imageTemplateName string = '<ImageTemplateName>' // Replace with image template name
param azureAdTenantId string // Replace with Microsoft Entra ID tenant ID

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
      version: 'latest'
    }
    customize: [
      {
        type: 'PowerShell'
        name: 'InstallChocolatey'
        inline: [
          'Set-ExecutionPolicy Bypass -Scope Process -Force'
          '[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072'
          'iex ((New-Object System.Net.WebClient).DownloadString("https://community.chocolatey.org/install.ps1"))'
        ]
        runElevated: true
        runAsSystem: true
      }
      {
        type: 'WindowsRestart'
        name: 'RestartAfterChocoInstall'
        restartCheckCommand: 'echo Restarted after Chocolatey install >> c:\\buildArtifacts\\azureImageBuilder.txt'
        restartTimeout: '5m'
      }
      {
        type: 'PowerShell'
        name: 'InstallApps'
        inline: [
          'choco install -y adobereader --force'
          'choco install -y microsoft-teams --force'
          'choco install -y onedrive --force'
          'choco install -y googlechrome --force'
          'choco install -y vscode --force'
          'choco install -y notepadplusplus --force'
          'New-Item -Path "HKLM:\\SOFTWARE\\Microsoft\\Teams" -Force'
          'New-ItemProperty -Path "HKLM:\\SOFTWARE\\Microsoft\\Teams" -Name "IsWVDEnvironment" -PropertyType DWORD -Value 1 -Force'
          'New-Item -Path "HKLM:\\Software\\Microsoft\\OneDrive" -Force'
          'New-ItemProperty -Path "HKLM:\\Software\\Microsoft\\OneDrive" -Name "AllUsersInstall" -PropertyType DWORD -Value 1 -Force'
          'New-Item -Path "HKLM:\\SOFTWARE\\Policies\\Microsoft\\OneDrive" -Force'
          'New-ItemProperty -Path "HKLM:\\SOFTWARE\\Policies\\Microsoft\\OneDrive" -Name "SilentAccountConfig" -PropertyType DWORD -Value 1 -Force'
          'New-ItemProperty -Path "HKLM:\\SOFTWARE\\Policies\\Microsoft\\OneDrive" -Name "KFMSilentOptIn" -PropertyType String -Value "${azureAdTenantId}" -Force'
          'New-ItemProperty -Path "HKLM:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run" -Name "OneDrive" -PropertyType String -Value "C:\\Program Files\\Microsoft OneDrive\\OneDrive.exe /background" -Force'
          'Write-Output "Apps installed successfully" | Out-File -FilePath "C:\\buildArtifacts\\installLog.txt"'
        ]
        runElevated: true
        runAsSystem: true
      }
      {
        type: 'PowerShell'
        name: 'AVDOptimize'
        inline: [
          'Set-ItemProperty -Path "HKLM:\\SOFTWARE\\Policies\\Microsoft\\Windows\\System" -Name "EnableCdp" -Value 0'
          'Invoke-WebRequest -Uri "https://query.prod.cms.rt.microsoft.com/cms/api/am/binary/RWrmXv" -OutFile "WebRTC.msi"'
          'Start-Process "C:\\Windows\\System32\\msiexec.exe" -ArgumentList "/i WebRTC.msi /quiet /norestart" -Wait'
          'Remove-Item "WebRTC.msi" -Force'
          'Write-Output "WebRTC Redirector Service installed for Teams optimization" | Out-File -FilePath "C:\\buildArtifacts\\installLog.txt" -Append'
        ]
        runElevated: true
        runAsSystem: true
      }
      {
        type: 'WindowsRestart'
        name: 'FinalRestart'
        restartCheckCommand: 'echo Image build final restart >> c:\\buildArtifacts\\azureImageBuilder.txt'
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