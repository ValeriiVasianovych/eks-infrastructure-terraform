output "gateway_class_name" {
  value       = var.gateway_class_name
  description = "Cluster-wide GatewayClass for ALB Gateways"

  depends_on = [helm_release.gateway_class_alb]
}

output "lb_controller_iam_role_arn" {
  value       = aws_iam_role.lbc_controller.arn
  description = "The IAM role ARN for the AWS Load Balancer Controller"
}
