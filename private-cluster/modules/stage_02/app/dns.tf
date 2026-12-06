# Same alias in both zones (split-horizon): the public one for the internet, the private one for
# VPN clients — inside the VPC the private zone shadows the public zone completely.

resource "aws_route53_record" "public" {
  depends_on = [kubernetes_manifest.http_route]

  allow_overwrite = true # takes over records created by hand earlier
  name            = var.hostname
  type            = "A"
  zone_id         = var.public_zone_id

  alias {
    evaluate_target_health = true
    name                   = var.alb_dns_name
    zone_id                = var.alb_zone_id
  }
}

resource "aws_route53_record" "private" {
  depends_on = [kubernetes_manifest.http_route]

  allow_overwrite = true
  name            = var.hostname
  type            = "A"
  zone_id         = var.private_zone_id

  alias {
    evaluate_target_health = true
    name                   = var.alb_dns_name
    zone_id                = var.alb_zone_id
  }
}
