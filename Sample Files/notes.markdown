# AVD Lab Troubleshooting and Verification

## Verification Commands
- **Resource Group**:
  ```powershell
  Get-AzResourceGroup -Name $rgName
  ```
  Confirms the resource group `rg-avd-lab` exists.

- **Networking**:
  ```powershell
  az network vnet show -g $rgName -n avd-vnet-lab
  ```
  Verifies VNet and subnet creation.

- **Image Build Status**:
  ```powershell
  Get-AzImageBuilderTemplateRunOutput -ResourceGroupName $rgName -ImageTemplateName "avd-image-template-lab" -RunOutputName "avdImageOutput"
  ```
  Checks if the image build completed (look for "Succeeded"). Logs at `C:\buildArtifacts\installLog.txt` for app installs.

- **Host Pool and Workspace**:
  ```powershell
  az desktopvirtualization hostpool show -g $rgName -n avd-pool-lab
  az desktopvirtualization workspace show -g $rgName -n avd-workspace-lab
  ```
  Confirms host pool and workspace creation, with application group linkage.

- **Session Host Registration**:
  ```powershell
  Get-AzWvdSessionHost -ResourceGroupName $rgName -HostPoolName avd-pool-lab
  ```
  Verifies `avd-vm-lab-01` is registered to the host pool.

- **Storage and File Share**:
  ```powershell
  az storage account show -g $rgName -n $storageName
  az storage share show --account-name $storageName --name profiles -g $rgName
  ```
  Confirms storage account and file share creation.

- **FSLogix Profile**:
  - After test login, check `\\$storageName.file.core.windows.net\profiles` in Azure Portal or Storage Explorer for a VHDX file named after the user’s SID.

- **Application Installation**:
  - Deploy a test VM with the image, then check:
    - Teams: Open Teams, go to Settings > About. Should show "AVD SlimCore Media Optimized".
    - OneDrive: Verify auto-start for all users (`C:\Program Files\Microsoft OneDrive\OneDrive.exe`).
    - Adobe Reader, Chrome, VSCode, Notepad++: Check `C:\Program Files` or Start Menu.

## Troubleshooting Commands
- **Image Build Failure**:
  - Check logs in Azure Portal: Image Builder > Templates > `avd-image-template-lab` > Run Output.
  - Verify `C:\buildArtifacts\installLog.txt` for app install errors.
  - Ensure managed identity has Contributor and VM Contributor roles:
    ```powershell
    Get-AzRoleAssignment -ObjectId (Get-AzUserAssignedIdentity -ResourceGroupName $rgName -Name "aib-identity-lab").PrincipalId
    ```

- **Session Host Not Registering**:
  ```powershell
  $token = New-AzWvdRegistrationInfo -ResourceGroupName $rgName -HostPoolName "avd-pool-lab" -ExpirationTime (Get-Date).AddHours(4)
  .\join-sessionhost.ps1
  ```
  Regenerate token and rerun.

- **FSLogix Access Denied**:
  ```powershell
  Install-Module -Name AzFilesHybrid -Force
  Import-Module AzFilesHybrid
  Debug-AzStorageAccountAuth -StorageAccountName $storageName -ResourceGroupName $rgName
  ```
  Runs diagnostics for Microsoft Entra Kerberos authentication.

- **Teams Media Optimization Failure**:
  - Verify registry key:
    ```powershell
    Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Teams" -Name "IsWVDEnvironment"
    ```
  - Ensure WebRTC Redirector Service installed:
    ```powershell
    Get-Service -Name "msrdcwebrtcsvc"
    ```
  - Check client: Windows App (1.3.252+) or Remote Desktop client (1.2.5405+).

- **General Deployment Errors**:
  - Add `-Verbose` to `New-AzResourceGroupDeployment` commands for detailed logs.
  - Check Azure Portal > Activity Log for error details.

## Manual Steps Required
- **Grant Admin Consent for Storage Account App**:
  - Portal: Microsoft Entra ID > App registrations > `[Storage Account] $storageName.file.core.windows.net` > API permissions > Grant admin consent.
  - Or PowerShell:
    ```powershell
    $app = Get-AzADServicePrincipal -DisplayName "[Storage Account] $storageName.file.core.windows.net"
    Grant-AzADAppPermission -ApplicationId $app.AppId -ApiId "00000003-0000-0000-c000-000000000000" -PermissionId "User.Read" -Type Scope
    ```

- **Disable MFA for Storage Account App**:
  - Portal: Microsoft Entra ID > Enterprise applications > `[Storage Account] $storageName.file.core.windows.net` > Conditional Access > Exclude from MFA policies.

## Testing
- Use Remote Desktop client (https://client.wvd.microsoft.com/arm/webclient).
- Subscribe to workspace `avd-workspace-lab`.
- Log in as test user and create a desktop file to verify FSLogix profile persistence.
- Test Teams (calls/meetings), OneDrive (auto-sync), and other apps.