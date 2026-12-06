variable "hosted_zone_name" {
  description = "Existing public Route53 zone."
  type        = string
}

variable "kube_prometheus_stack_version" {
  description = "Version of the kube-prometheus-stack Helm chart"
  type        = string
  default     = "75.15.0"
}

variable "app_image" {
  description = "Container image of the public application"
  type        = string
  default     = "valeriivasianovych/nodejs-application:v1"
}

variable "app_replicas" {
  description = "Number of application pods"
  type        = number
  default     = 2
}
