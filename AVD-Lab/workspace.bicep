param location string = resourceGroup().location
param workspaceName string = 'avd-workspace-lab'
param appGroupId string

resource workspace 'Microsoft.DesktopVirtualization/workspaces@2024-04-03' = {
  name: workspaceName
  location: location
  properties: {
    applicationGroupReferences: [appGroupId]
  }
}

output workspaceId string = workspace.id
