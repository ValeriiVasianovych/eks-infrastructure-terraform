variable "automation_role_arn" {
  description = "The ARN of the automation role"
  type        = string
}

variable "client_cidr_block" {
  description = "CIDR assigned to Client VPN clients. Must not overlap the VPC."
  type        = string
  default     = "172.16.0.0/22"
}

variable "env" {
  description = "The environment"
  type        = string
  # default     = "development"
}

variable "prefix_name" {
  description = "The name prefix of the EKS cluster"
  type        = string
  # default     = "new-eks-cluster"
}

variable "region" {
  description = "The AWS region"
  type        = string
  # default     = "us-east-1"
}

variable "vpn_client_cert_arn" {
  description = "ACM ARN of the client root certificate chain for Client VPN mutual authentication"
  type        = string
}

variable "vpn_server_cert_arn" {
  description = "The ARN of the VPN server certificate"
  type        = string
}

locals {
  capacity_type   = "ON_DEMAND"
  cluster_version = "1.37"
  desired_size    = 2
  instance_types  = "t3.small"
  max_size        = 10
  max_unavailable = 1
  min_size        = 2

  # Addon versions
  coredns_version        = "v1.14.7-eksbuild.22"
  ebs_csi_version        = "v1.69.0-eksbuild.1"
  kube_proxy_version     = "v1.37.0-eksbuild.39"
  metrics_server_version = "v0.8.1-eksbuild.22"
  pod_identity_version   = "v1.4.0-eksbuild.3"
  vpc_cni_version        = "v1.23.2-eksbuild.8"

  # Charts versions
  cluster_autoscaler_version = "9.52.1"
  lb_controller_version      = "3.6.3"
}
