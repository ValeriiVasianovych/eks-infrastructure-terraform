variable "account_id" {
  description = "The AWS account ID (used in ALB tags)"
  type        = string
}

variable "cluster_name" {
  description = "The name of the EKS cluster. ALB names are derived from it and must stay within 32 characters"
  type        = string
}

variable "env" {
  description = "The environment (dev, prod). Public hostnames live under <env>.<hosted_zone_name>"
  type        = string
}

variable "external_alb_security_group_id" {
  description = "Security group of the internet-facing ALB (80/443 from 0.0.0.0/0), created in stage-01"
  type        = string
}

variable "gateway_class_name" {
  description = "Cluster-wide GatewayClass for ALB Gateways, created in stage-01"
  type        = string
  default     = "aws-alb"
}

variable "hosted_zone_name" {
  description = "Name of the existing Route53 zones (public + private with the same name, split-horizon)"
  type        = string
}

variable "internal_alb_security_group_id" {
  description = "Security group of the internal ALB (HTTP from Client VPN only), created in stage-01"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets for the internal ALB"
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "Public subnets for the internet-facing ALB"
  type        = list(string)
}

variable "ssl_policy" {
  description = "TLS policy of the external HTTPS listener"
  type        = string
  default     = "ELBSecurityPolicy-TLS13-1-2-2021-06"
}

variable "vpc_id" {
  description = "VPC associated with the private hosted zone"
  type        = string
}
