output "resource_group_name" {
  description = "Name of the resource group."
  value       = azurerm_resource_group.main.name
}

output "aks_cluster_name" {
  description = "Name of the AKS cluster."
  value       = azurerm_kubernetes_cluster.main.name
}

output "acr_name" {
  description = "Name of the Azure Container Registry."
  value       = azurerm_container_registry.main.name
}

output "acr_login_server" {
  description = "Login server for pushing images, e.g. myregistry.azurecr.io."
  value       = azurerm_container_registry.main.login_server
}

output "kube_config_command" {
  description = "Command to fetch kubeconfig for this cluster."
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.main.name} --name ${azurerm_kubernetes_cluster.main.name}"
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID used by the AKS OMS agent."
  value       = azurerm_log_analytics_workspace.main.id
}
