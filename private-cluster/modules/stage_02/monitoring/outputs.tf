output "grafana_hostname" {
  value       = local.grafana_hostname
  description = "Grafana hostname (internal Gateway, VPN only)"

  depends_on = [kubernetes_manifest.http_route]
}

output "prometheus_hostname" {
  value       = local.prometheus_hostname
  description = "Prometheus hostname (internal Gateway, VPN only)"

  depends_on = [kubernetes_manifest.http_route]
}
