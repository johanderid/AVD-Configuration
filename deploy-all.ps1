# Description: Orchestrates the full AVD lab deployment in order, including new image with requested apps.

$location = "EastUS"
$rgName = "rg-avd-lab"
$storageName = "avdfslogixlab$(Get-Random -Minimum 1000 -Maximum 9999)"
$userPrincipalName = Read-Host "Enter test user UPN (e.g., user@domain.com)"
$tenantId = (Get-AzContext).Tenant.Id # Or manually from Azure Portal > Microsoft Entra ID > Overview

Write-Host "Step 1: Creating resource group..."
.\prerequisites.ps1

Write-Host "Step 2: Deploying networking..."
$subnetDeployment = New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\networking.bicep -Verbose
$subnetId = $subnetDeployment.Outputs.subnetId.value

Write-Host "Step 3: Setting up image builder..."
.\image-builder-setup.ps1

Write-Host "Step 4: Deploying image template and building image..."
$identityResourceId = (Get-AzUserAssignedIdentity -ResourceGroupName $rgName -Name "aib-identity-lab").Id
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\image-template.bicep -identityId $identityResourceId -azureAdTenantId $tenantId -Verbose
Invoke-AzResourceAction -ResourceGroupName $rgName -ResourceType Microsoft.VirtualMachineImages/imageTemplates -ResourceName "avd-image-template-lab" -Action Run -Force
Write-Host "Waiting for image build to complete (check portal for status)..."
Start-Sleep -Seconds 600 # Adjust based on build time (10-20 mins with apps)
$imageVersionId = (Get-AzGalleryImageVersion -ResourceGroupName $rgName -GalleryName "avd-gallery-lab" -GalleryImageName "avd-golden-lab").Id

Write-Host "Step 5: Deploying host pool and workspace..."
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\hostpool.bicep -Verbose

Write-Host "Step 6: Deploying session host..."
$adminPassword = (New-Guid).ToString()
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\sessionhost.bicep -imageVersionId $imageVersionId -subnetId $subnetId -adminPassword $adminPassword -Verbose

Write-Host "Step 7: Joining session host to host pool..."
.\join-sessionhost.ps1

Write-Host "Step 8: Deploying FSLogix storage..."
New-AzResourceGroupDeployment -ResourceGroupName $rgName -TemplateFile .\storage.bicep -storageName $storageName -Verbose

Write-Host "Step 9: Assigning FSLogix permissions..."
$fslogixPermissionsScript = Get-Content .\fslogix-permissions.ps1 -Raw
$fslogixPermissionsScript = $fslogixPermissionsScript -replace '<storage-name-from-previous-step>', $storageName
$fslogixPermissionsScript | Set-Content .\fslogix-permissions-temp.ps1
.\fslogix-permissions-temp.ps1
Remove-Item .\fslogix-permissions-temp.ps1

Write-Host "Step 10: Configuring FSLogix on session host..."
$fslogixConfigScript = Get-Content .\fslogix-config.ps1 -Raw
$fslogixConfigScript = $fslogixConfigScript -replace '<storage-name-from-previous-step>', $storageName
$fslogixConfigScript | Set-Content .\fslogix-config-temp.ps1
.\fslogix-config-temp.ps1
Remove-Item .\fslogix-config-temp.ps1

Write-Host "Step 11: Assigning user to application group..."
$userAssignmentScript = Get-Content .\user-assignment.ps1 -Raw
$userAssignmentScript = $userAssignmentScript -replace '<user@domain.com>', $userPrincipalName
$userAssignmentScript | Set-Content .\user-assignment-temp.ps1
.\user-assignment-temp.ps1
Remove-Item .\user-assignment-temp.ps1

Write-Host "Deployment complete. Run .\cleanup.ps1 to remove resources when done."
Write-Host "Storage Account Name: $storageName"