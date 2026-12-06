# Internal names live in the private zone only (created in the gateways module):
#   grafana.dev.internal.<zone>, prometheus.dev.internal.<zone> -> internal Gateway ALB
# Client VPN pushes VPC DNS (10.0.0.2) so these names resolve from the VPN.

resource "aws_route53_record" "grafana" {
  depends_on = [kubernetes_manifest.http_route]

  allow_overwrite = true
  name            = local.grafana_record_name
  type            = "A"
  zone_id         = var.private_zone_id

  alias {
    evaluate_target_health = true
    name                   = var.alb_dns_name
    zone_id                = var.alb_zone_id
  }
}

resource "aws_route53_record" "prometheus" {
  depends_on = [kubernetes_manifest.http_route]

  allow_overwrite = true
  name            = local.prometheus_record_name
  type            = "A"
  zone_id         = var.private_zone_id

  alias {
    evaluate_target_health = true
    name                   = var.alb_dns_name
    zone_id                = var.alb_zone_id
  }
}
