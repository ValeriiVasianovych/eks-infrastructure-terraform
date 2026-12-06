
variable "cluster_name" {
  description = "The name of the EKS cluster"
  type        = string
  default     = ""
}

variable "env" {
  description = "The environment"
  type        = string
  default     = ""
}

variable "gateway_api_version" {
  description = "Gateway API standard CRDs version (release tag of kubernetes-sigs/gateway-api)"
  type        = string
  default     = "v1.6.0"
}

variable "gateway_class_name" {
  description = "Name of the cluster-wide GatewayClass for ALB Gateways"
  type        = string
  default     = "aws-alb"
}

variable "lb_controller_version" {
  description = "Version of Load Balancer Controller (Helm chart = app version since v3). Its CRDs are installed from the same tag"
  type        = string
  default     = ""
}

variable "prefix_name" {
  description = "The name prefix of the EKS cluster"
  type        = string
  default     = ""
}

variable "vpc_id" {
  description = "The VPC ID where the Load Balancer Controller will be deployed"
  type        = string
  default     = ""
}
