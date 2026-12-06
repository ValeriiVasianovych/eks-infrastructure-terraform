locals {
  # Internal (private zone + internal Gateway + VPN): grafana.dev.internal.<zone>
  grafana_record_name    = "grafana.${var.env}.internal"
  prometheus_record_name = "prometheus.${var.env}.internal"

  grafana_hostname    = "${local.grafana_record_name}.${var.hosted_zone_name}"
  prometheus_hostname = "${local.prometheus_record_name}.${var.hosted_zone_name}"

  # Services exposed through the internal Gateway (Services are created by kube-prometheus-stack)
  routes = {
    grafana = {
      hostname          = local.grafana_hostname
      service_name      = "kube-prometheus-stack-grafana"
      service_port      = 80
      health_check_path = "/api/health"
    }
    prometheus = {
      hostname          = local.prometheus_hostname
      service_name      = "kube-prometheus-stack-prometheus"
      service_port      = 9090
      health_check_path = "/-/healthy"
    }
  }
}
