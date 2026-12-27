output "cluster_name" { value = module.eks.cluster_name }
output "region" { value = var.region }
output "update_kubeconfig_command" {
  value = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}
