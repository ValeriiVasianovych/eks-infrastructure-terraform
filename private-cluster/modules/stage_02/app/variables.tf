variable "alb_dns_name" {
  description = "DNS name of the external Gateway ALB (gateways module output)"
  type        = string
}

variable "alb_zone_id" {
  description = "Canonical hosted zone ID of the external Gateway ALB (gateways module output)"
  type        = string
}

variable "container_port" {
  description = "Port the application listens on inside the container"
  type        = number
  default     = 3000
}

variable "cpu_request" {
  description = "CPU request per pod"
  type        = string
  default     = "50m"
}

variable "gateway_parent_ref" {
  description = "parentRef of the external Gateway HTTPS listener (gateways module output external_parent_ref)"
  type = object({
    group       = string
    kind        = string
    name        = string
    namespace   = string
    sectionName = string
  })
}

variable "health_check_path" {
  description = "HTTP path for the readiness probe and the ALB target group health check"
  type        = string
  default     = "/"
}

variable "hostname" {
  description = "Public hostname, e.g. app.dev.<zone>. Must be covered by the Gateway wildcard certificate"
  type        = string
}

variable "image" {
  description = "Container image with tag, e.g. valeriivasianovych/nodejs-app:v1"
  type        = string
}

variable "memory_limit" {
  description = "Memory limit per pod"
  type        = string
  default     = "256Mi"
}

variable "memory_request" {
  description = "Memory request per pod"
  type        = string
  default     = "64Mi"
}

variable "name" {
  description = "Application name: used for the namespace, Deployment, Service and HTTPRoute"
  type        = string
}

variable "private_zone_id" {
  description = "Private Route53 zone (VPN clients resolve through it), gateways module output"
  type        = string
}

variable "public_zone_id" {
  description = "Public Route53 zone, gateways module output"
  type        = string
}

variable "replicas" {
  description = "Number of pods"
  type        = number
  default     = 2
}

variable "route_namespace_labels" {
  description = "Namespace labels allowed by the external Gateway (gateways module output external_route_namespace_labels)"
  type        = map(string)
}

variable "service_port" {
  description = "Service port (ClusterIP) in front of the pods"
  type        = number
  default     = 80
}
