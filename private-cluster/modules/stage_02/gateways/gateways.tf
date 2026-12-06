resource "kubernetes_manifest" "gateway_internal" {
  depends_on = [kubernetes_manifest.lbconfig_internal]

  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "Gateway"
    metadata = {
      name      = local.internal_gateway_name
      namespace = local.namespace
    }
    spec = {
      gatewayClassName = var.gateway_class_name
      infrastructure = {
        parametersRef = {
          group = "gateway.k8s.aws"
          kind  = "LoadBalancerConfiguration"
          name  = local.internal_gateway_name
        }
      }
      listeners = [
        {
          name     = local.internal_listener_name
          protocol = "HTTP"
          port     = 80
          allowedRoutes = {
            namespaces = {
              from     = "Selector"
              selector = { matchLabels = local.internal_route_namespace_labels }
            }
          }
        }
      ]
    }
  }

  wait {
    condition {
      type   = "Programmed"
      status = "True"
    }
  }

  timeouts {
    create = "10m"
    update = "10m"
  }
}

resource "kubernetes_manifest" "gateway_external" {
  depends_on = [kubernetes_manifest.lbconfig_external]

  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "Gateway"
    metadata = {
      name      = local.external_gateway_name
      namespace = local.namespace
    }
    spec = {
      gatewayClassName = var.gateway_class_name
      infrastructure = {
        parametersRef = {
          group = "gateway.k8s.aws"
          kind  = "LoadBalancerConfiguration"
          name  = local.external_gateway_name
        }
      }
      listeners = [
        {
          name     = "http"
          protocol = "HTTP"
          port     = 80
          allowedRoutes = {
            namespaces = { from = "Same" }
          }
        },
        {
          name     = local.external_listener_name
          protocol = "HTTPS"
          port     = 443
          hostname = local.wildcard_domain
          allowedRoutes = {
            namespaces = {
              from     = "Selector"
              selector = { matchLabels = local.external_route_namespace_labels }
            }
          }
        }
      ]
    }
  }

  wait {
    condition {
      type   = "Programmed"
      status = "True"
    }
  }

  timeouts {
    create = "10m"
    update = "10m"
  }
}
