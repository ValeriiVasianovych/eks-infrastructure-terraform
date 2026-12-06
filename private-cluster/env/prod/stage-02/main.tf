terraform {
  required_version = ">= 1.5.7"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.59"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.36"
    }
  }

  backend "s3" {
    bucket       = "terraform-states-vv"
    encrypt      = true
    key          = "aws-eks-automation/private/prod/stage-02/infra.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = local.vpc_region

  default_tags {
    tags = {
      Environment = local.vpc_env
      ManagedBy   = "Terraform"
      Owner       = "Valerii Vasianovych"
      Project     = "AWS EKS Kubernetes Infra Automation"
      Stage       = "Stage 2 - Setup Resources Provisioning"
    }
  }
}

provider "helm" {
  kubernetes = {
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.eks.certificate_authority[0].data)
    host                   = local.cluster_endpoint

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", local.vpc_region]
      command     = "aws"
    }
  }
}

provider "kubernetes" {
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.eks.certificate_authority[0].data)
  host                   = local.cluster_endpoint

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    args        = ["eks", "get-token", "--cluster-name", local.cluster_name, "--region", local.vpc_region]
    command     = "aws"
  }
}

# Platform edge: Gateways (internal + external ALB), wildcard certificate, private zone, HTTP->HTTPS redirect
module "gateways" {
  source = "../../../modules/stage_02/gateways"

  account_id         = data.aws_caller_identity.current.account_id
  cluster_name       = local.cluster_name
  env                = local.vpc_env
  gateway_class_name = local.gateway_class_name
  hosted_zone_name   = var.hosted_zone_name
  vpc_id             = local.vpc_id

  external_alb_security_group_id = local.external_alb_security_group_id
  internal_alb_security_group_id = local.internal_alb_security_group_id
  private_subnet_ids             = local.private_subnet_ids
  public_subnet_ids              = local.public_subnet_ids
}

# Grafana + Prometheus on the internal Gateway (VPN only)
module "monitoring" {
  source = "../../../modules/stage_02/monitoring"

  env              = local.vpc_env
  hosted_zone_name = var.hosted_zone_name

  kube_prometheus_stack_version = var.kube_prometheus_stack_version

  alb_dns_name           = module.gateways.internal_alb_dns_name
  alb_zone_id            = module.gateways.internal_alb_zone_id
  gateway_parent_ref     = module.gateways.internal_parent_ref
  private_zone_id        = module.gateways.private_zone_id
  route_namespace_labels = module.gateways.internal_route_namespace_labels
}

# Public application on the external Gateway: https://app.<env>.<zone>
module "app" {
  source = "../../../modules/stage_02/app"

  name     = "app"
  hostname = "app.${module.gateways.base_domain}"
  image    = var.app_image
  replicas = var.app_replicas

  alb_dns_name           = module.gateways.external_alb_dns_name
  alb_zone_id            = module.gateways.external_alb_zone_id
  gateway_parent_ref     = module.gateways.external_parent_ref
  private_zone_id        = module.gateways.private_zone_id
  public_zone_id         = module.gateways.public_zone_id
  route_namespace_labels = module.gateways.external_route_namespace_labels
}
