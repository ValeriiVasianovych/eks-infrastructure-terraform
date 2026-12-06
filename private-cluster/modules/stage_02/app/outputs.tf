output "hostname" {
  value       = var.hostname
  description = "Public hostname of the application"
}

output "namespace" {
  value       = kubernetes_namespace_v1.app.metadata[0].name
  description = "Namespace of the application"
}

output "url" {
  value       = "https://${var.hostname}"
  description = "Public URL of the application"

  depends_on = [
    aws_route53_record.private,
    aws_route53_record.public,
  ]
}
