#Create Storage Account and File Share:

$storageName = "avdfslogixlab$(Get-Random -Minimum 1000 -Maximum 9999)"
New-AzStorageAccount -ResourceGroupName $rgName -Name $storageName -Location "EastUS" -SkuName Premium_LRS -Kind FileStorage
$shareName = "profiles"
New-AzStorageShare -Name $shareName -Context (Get-AzStorageAccount -ResourceGroupName $rgName -Name $storageName).Context

#Enable Azure AD Kerberos Authentication:
Set-AzStorageAccount -ResourceGroupName $rgName -Name $storageName -EnableAzureActiveDirectoryKerberosForFile $true

#Grant admin consent
$app = Get-AzADServicePrincipal -DisplayName "[Storage Account] $storageName.file.core.windows.net"
Grant-AzADAppPermission -ApplicationId $app.AppId -ApiId "00000003-0000-0000-c000-000000000000" -PermissionId "User.Read" -Type Scope

#Assign Share-Level Permissions:
$userObjectId = (Get-AzADUser -UserPrincipalName "<user@domain.com>").Id
New-AzRoleAssignment -ObjectId $userObjectId -RoleDefinitionName "Storage File Data SMB Share Contributor" -Scope "/subscriptions/$(Get-AzContext).Subscription.Id/resourceGroups/$rgName/providers/Microsoft.Storage/storageAccounts/$storageName"