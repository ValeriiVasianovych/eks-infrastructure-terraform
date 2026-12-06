resource "kubernetes_namespace_v1" "gateway" {
  metadata {
    name = local.namespace
  }
}

resource "kubernetes_manifest" "lbconfig_internal" {
  depends_on = [kubernetes_namespace_v1.gateway]

  manifest = {
    apiVersion = "gateway.k8s.aws/v1"
    kind       = "LoadBalancerConfiguration"
    metadata = {
      name      = local.internal_gateway_name
      namespace = local.namespace
    }
    spec = {
      loadBalancerName                = local.internal_alb_name
      scheme                          = "internal"
      loadBalancerSubnets             = [for id in var.private_subnet_ids : { identifier = id }]
      securityGroups                  = [var.internal_alb_security_group_id]
      manageBackendSecurityGroupRules = false
      tags                            = local.alb_tags
    }
  }

  lifecycle {
    precondition {
      condition     = length(local.internal_alb_name) <= 32
      error_message = "ALB name ${local.internal_alb_name} is longer than 32 characters."
    }
  }
}

resource "kubernetes_manifest" "lbconfig_external" {
  depends_on = [kubernetes_namespace_v1.gateway]

  manifest = {
    apiVersion = "gateway.k8s.aws/v1"
    kind       = "LoadBalancerConfiguration"
    metadata = {
      name      = local.external_gateway_name
      namespace = local.namespace
    }
    spec = {
      loadBalancerName                = local.external_alb_name
      scheme                          = "internet-facing"
      loadBalancerSubnets             = [for id in var.public_subnet_ids : { identifier = id }]
      securityGroups                  = [var.external_alb_security_group_id]
      manageBackendSecurityGroupRules = false
      listenerConfigurations = [
        {
          protocolPort       = "HTTPS:443"
          defaultCertificate = aws_acm_certificate_validation.wildcard.certificate_arn
          sslPolicy          = var.ssl_policy
          alpnPolicy         = "None"
        }
      ]
      tags = local.alb_tags
    }
  }

  lifecycle {
    precondition {
      condition     = length(local.external_alb_name) <= 32
      error_message = "ALB name ${local.external_alb_name} is longer than 32 characters."
    }
  }
}
