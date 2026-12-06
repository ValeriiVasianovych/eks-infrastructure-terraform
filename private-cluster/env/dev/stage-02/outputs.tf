output "app_url" {
  value       = module.app.url
  description = "Public URL of the application (external Gateway)"
}

output "external_alb_dns_name" {
  value       = module.gateways.external_alb_dns_name
  description = "Internet-facing Gateway ALB"
}

output "grafana_hostname" {
  value       = module.monitoring.grafana_hostname
  description = "Grafana hostname (internal Gateway, VPN only)"
}

output "internal_alb_dns_name" {
  value       = module.gateways.internal_alb_dns_name
  description = "Internal Gateway ALB (VPN only)"
}

output "prometheus_hostname" {
  value       = module.monitoring.prometheus_hostname
  description = "Prometheus hostname (internal Gateway, VPN only)"
}
