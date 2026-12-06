locals {
  namespace = "gateway"

  internal_gateway_name  = "internal"
  internal_listener_name = "http"
  external_gateway_name  = "external"
  external_listener_name = "https"

  internal_alb_name = "${var.cluster_name}-gw-int"
  external_alb_name = "${var.cluster_name}-gw-ext"

  internal_route_namespace_labels = { "gateway-access/internal" = "true" }
  external_route_namespace_labels = { "gateway-access/external" = "true" }

  base_domain     = "${var.env}.${var.hosted_zone_name}"
  wildcard_domain = "*.${local.base_domain}"

  alb_tags = {
    account_id  = var.account_id
    environment = var.env
  }
}
