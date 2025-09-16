$identityName = "aib-identity-lab"
New-AzUserAssignedIdentity -ResourceGroupName $rgName -Name $identityName -Location $location
$identityId = (Get-AzUserAssignedIdentity -ResourceGroupName $rgName -Name $identityName).PrincipalId
$subscriptionId = (Get-AzContext).Subscription.Id
New-AzRoleAssignment -ObjectId $identityId -RoleDefinitionName "Contributor" -Scope "/subscriptions/$subscriptionId/resourceGroups/$rgName"
New-AzRoleAssignment -ObjectId $identityId -RoleDefinitionName "Virtual Machine Contributor" -Scope "/subscriptions/$subscriptionId/resourceGroups/$rgName"