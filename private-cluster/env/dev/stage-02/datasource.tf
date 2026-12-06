data "aws_caller_identity" "current" {}

data "terraform_remote_state" "terraform-states-vv" {
  backend = "s3"
  config = {
    bucket  = "terraform-states-vv"
    encrypt = true
    key     = "aws-eks-automation/private/dev/stage-01/infra.tfstate"
    region  = "us-east-1"
  }
}

locals {
  # VPC values
  vpc_env    = data.terraform_remote_state.terraform-states-vv.outputs.vpc_env
  vpc_id     = data.terraform_remote_state.terraform-states-vv.outputs.vpc_id
  vpc_region = data.terraform_remote_state.terraform-states-vv.outputs.vpc_region

  # Subnet values
  private_subnet_ids = data.terraform_remote_state.terraform-states-vv.outputs.private_subnet_ids
  public_subnet_ids  = data.terraform_remote_state.terraform-states-vv.outputs.public_subnet_ids

  # Gateway API (stage-01 lb-controller module); try() keeps plan working before stage-01 exports it
  gateway_class_name = try(data.terraform_remote_state.terraform-states-vv.outputs.gateway_class_name, "aws-alb")

  external_alb_security_group_id = data.terraform_remote_state.terraform-states-vv.outputs.external_alb_security_group_id
  internal_alb_security_group_id = data.terraform_remote_state.terraform-states-vv.outputs.internal_alb_security_group_id

  # EKS Cluster values
  cluster_endpoint = data.terraform_remote_state.terraform-states-vv.outputs.cluster_endpoint
  cluster_name     = data.terraform_remote_state.terraform-states-vv.outputs.cluster_name
}

data "aws_eks_cluster" "eks" {
  name = local.cluster_name
}

data "aws_eks_cluster_auth" "eks" {
  name = local.cluster_name
}
