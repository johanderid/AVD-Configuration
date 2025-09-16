# Sample AVD Deployment Documentation

## Verification Steps
- **Resource Group**:
  ```powershell
  Get-AzResourceGroup -Name <ResourceGroup>
  ```
  Confirms the resource group exists.

- **Networking**:
  ```powershell
  az network vnet show -g <ResourceGroup> -n <VNetName>
  ```
  Verifies VNet and subnet creation.

- **Image Build**:
  ```powershell
  Get-AzImageBuilderTemplateRunOutput -ResourceGroupName <ResourceGroup> -ImageTemplateName <ImageTemplateName> -RunOutputName <RunOutputName>
  ```
  Checks if the image build completed. Logs at `C:\buildArtifacts\installLog.txt`.

- **Host Pool**:
  ```powershell
  az desktopvirtualization hostpool show -g <ResourceGroup> -n <HostPoolName>
  ```
  Confirms host pool creation.

- **Session Host**:
  ```powershell
  Get-AzWvdSessionHost -ResourceGroupName <ResourceGroup> -HostPoolName <HostPoolName>
  ```
  Verifies session host registration.

- **FSLogix**:
  - Check `\\<StorageAccountName>.file.core.windows.net\<ShareName>` for VHDX files after user login.

- **Applications**:
  - Test VM: Verify Teams (Settings > About shows "AVD SlimCore Media Optimized"), OneDrive (auto-starts), and other apps in `C:\Program Files`.

## Troubleshooting
- **Image Build Failure**: Check logs in Azure Portal (Image Builder > Templates > <ImageTemplateName>).
- **Session Host Registration**:
  ```powershell
  $token = New-AzWvdRegistrationInfo -ResourceGroupName <ResourceGroup> -HostPoolName <HostPoolName> -ExpirationTime (Get-Date).AddHours(4)
  ```
- **FSLogix Access**:
  ```powershell
  Debug-AzStorageAccountAuth -StorageAccountName <StorageAccountName> -ResourceGroupName <ResourceGroup>
  ```