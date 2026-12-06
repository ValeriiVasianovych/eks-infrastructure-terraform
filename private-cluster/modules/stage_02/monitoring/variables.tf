
variable "alb_dns_name" {
  description = "DNS name of the internal Gateway ALB (gateways module output)"
  type        = string
}

variable "alb_zone_id" {
  description = "Canonical hosted zone ID of the internal Gateway ALB (gateways module output)"
  type        = string
}

variable "env" {
  description = "The environment"
  type        = string
  default     = ""
}

variable "gateway_parent_ref" {
  description = "parentRef of the internal Gateway listener (gateways module output internal_parent_ref)"
  type = object({
    group       = string
    kind        = string
    name        = string
    namespace   = string
    sectionName = string
  })
}

variable "hosted_zone_name" {
  description = "The hosted zone name"
  type        = string
  default     = ""
}

variable "kube_prometheus_stack_version" {
  description = "Version of the kube-prometheus-stack Helm chart"
  type        = string
  default     = ""
}

variable "private_zone_id" {
  description = "Private Route53 zone for internal names (gateways module output)"
  type        = string
}

variable "route_namespace_labels" {
  description = "Namespace labels allowed by the internal Gateway (gateways module output internal_route_namespace_labels)"
  type        = map(string)
}
