output "internal_parent_ref" {
  value = {
    group       = "gateway.networking.k8s.io"
    kind        = "Gateway"
    name        = local.internal_gateway_name
    namespace   = local.namespace
    sectionName = local.internal_listener_name
  }
  description = "parentRef for routes on the internal Gateway (HTTP, VPN only)"
}

output "external_parent_ref" {
  value = {
    group       = "gateway.networking.k8s.io"
    kind        = "Gateway"
    name        = local.external_gateway_name
    namespace   = local.namespace
    sectionName = local.external_listener_name
  }
  description = "parentRef for routes on the external Gateway (HTTPS listener)"
}

# Labels a namespace needs to attach routes to the Gateway
output "internal_route_namespace_labels" {
  value       = local.internal_route_namespace_labels
  description = "Namespace labels allowed by the internal Gateway"
}

output "external_route_namespace_labels" {
  value       = local.external_route_namespace_labels
  description = "Namespace labels allowed by the external Gateway"
}

# ALB endpoints for Route53 aliases
output "internal_alb_dns_name" {
  value       = data.aws_lb.internal.dns_name
  description = "DNS name of the internal ALB"
}

output "internal_alb_zone_id" {
  value       = data.aws_lb.internal.zone_id
  description = "Canonical hosted zone ID of the internal ALB"
}

output "external_alb_dns_name" {
  value       = data.aws_lb.external.dns_name
  description = "DNS name of the internet-facing ALB"
}

output "external_alb_zone_id" {
  value       = data.aws_lb.external.zone_id
  description = "Canonical hosted zone ID of the internet-facing ALB"
}

# DNS
output "base_domain" {
  value       = local.base_domain
  description = "Public app domain: <app>.<base_domain>, covered by the wildcard certificate"
}

output "private_zone_id" {
  value       = aws_route53_zone.private.zone_id
  description = "Private Route53 zone ID (split-horizon, passed through from stage-01)"
}

output "public_zone_id" {
  value       = data.aws_route53_zone.public.zone_id
  description = "Public Route53 zone ID"
}

output "wildcard_certificate_arn" {
  value       = aws_acm_certificate_validation.wildcard.certificate_arn
  description = "ACM wildcard certificate on the external HTTPS listener"
}
