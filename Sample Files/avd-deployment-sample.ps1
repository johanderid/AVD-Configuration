# Sample script to automate Azure Virtual Desktop (AVD) deployment using PowerShell and Bicep.

# Parameters
$location = "<AzureRegion>"  # e.g., EastUS
$rgName = "<ResourceGroup>"  # Resource group name
$tenantId = "<TenantId>"     # Microsoft Entra ID tenant ID
$adminPassword = "<AdminPassword>"  # VM admin password (e.g., generate with New-Guid)
$userUPN = "<UserUPN>"      # User for AVD access (e.g., user@domain.com)

# Create resource group
New-AzResourceGroup -Name $rgName -Location $location -Force

# Deploy networking (VNet, subnet, NSG)
$networkDeployment = New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile "networking.bicep" -Verbose
$subnetId = $networkDeployment.Outputs.subnetId.value

# Set up Azure Image Builder (managed identity, gallery, image definition)
New-AzUserAssignedIdentity -ResourceGroupName $rgName -Name "<IdentityName>" -Location $location
$identityId = (Get-AzUserAssignedIdentity -ResourceGroupName $rgName -Name "<IdentityName>").PrincipalId
New-AzRoleAssignment -ObjectId $identityId -RoleDefinitionName "Contributor" -Scope "/subscriptions/<SubscriptionId>/resourceGroups/$rgName"
New-AzRoleAssignment -ObjectId $identityId -RoleDefinitionName "Virtual Machine Contributor" -Scope "/subscriptions/<SubscriptionId>/resourceGroups/$rgName"
New-AzGallery -GalleryName "<GalleryName>" -ResourceGroupName $rgName -Location $location
New-AzGalleryImageDefinition -GalleryName "<GalleryName>" -ResourceGroupName $rgName -Location $location -Name "<ImageDefinitionName>" -OsState Generalized -OsType Windows -Publisher "MicrosoftWindowsDesktop" -Offer "windows-11" -Sku "win11-23h2-avd-m365"

# Deploy golden image
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile "image-template.bicep" -identityId $identityId -azureAdTenantId $tenantId -Verbose
Invoke-AzResourceAction -ResourceGroupName $rgName -ResourceType Microsoft.VirtualMachineImages/imageTemplates -ResourceName "<ImageTemplateName>" -Action Run -Force
$imageVersionId = (Get-AzGalleryImageVersion -ResourceGroupName $rgName -GalleryName "<GalleryName>" -GalleryImageName "<ImageDefinitionName>").Id

# Deploy host pool, application group, and workspace
$hostpoolDeployment = New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile "hostpool.bicep" -Verbose
$hostPoolId = $hostpoolDeployment.Outputs.hostPoolId.value
$appGroupId = $hostpoolDeployment.Outputs.appGroupId.value

# Deploy session host
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile "sessionhost.bicep" -imageVersionId $imageVersionId -subnetId $subnetId -adminPassword $adminPassword -Verbose

# Join session host to host pool
$token = New-AzWvdRegistrationInfo -ResourceGroupName $rgName -HostPoolName "<HostPoolName>" -ExpirationTime (Get-Date).AddHours(4)
$script = @"
Invoke-WebRequest -Uri 'https://query.prod.cms.rt.microsoft.com/cms/api/am/binary/RE4C4x3' -OutFile 'RDInfraAgent.msi'
msiexec /i RDInfraAgent.msi /quiet REGISTRATIONTOKEN=$($token.RegistrationToken)
"@
Invoke-AzVMRunCommand -ResourceGroupName $rgName -VMName "<SessionHostName>" -CommandId 'RunPowerShellScript' -ScriptString $script

# Deploy storage and FSLogix
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile "storage.bicep" -Verbose
$storageAccount = Get-AzStorageAccount -ResourceGroupName $rgName -Name "<StorageAccountName>"
Set-AzStorageAccount -ResourceGroupName $rgName -Name "<StorageAccountName>" -EnableAzureActiveDirectoryDomainServicesForFile $true
$script = @"
Invoke-WebRequest -Uri 'https://query.prod.cms.rt.microsoft.com/cms/api/am/binary/RE5eVib' -OutFile 'FSLogix.msi'
msiexec /i FSLogix.msi /quiet
New-Item -Path "HKLM:\Software\FSLogix\Profiles" -Force
New-ItemProperty -Path "HKLM:\Software\FSLogix\Profiles" -Name "Enabled" -PropertyType DWORD -Value 1 -Force
New-ItemProperty -Path "HKLM:\Software\FSLogix\Profiles" -Name "VHDLocations" -PropertyType String -Value "\\<StorageAccountName>.file.core.windows.net\<ShareName>" -Force
"@
Invoke-AzVMRunCommand -ResourceGroupName $rgName -VMName "<SessionHostName>" -CommandId 'RunPowerShellScript' -ScriptString $script

# Assign user to application group
New-AzRoleAssignment -SignInName $userUPN -RoleDefinitionName "Desktop Virtualization User" -Scope $appGroupId

Write-Output "AVD deployment completed. Verify in Azure Portal or use documentation for checks."