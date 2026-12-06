# Exposure through the shared external Gateway (HTTPS listener).
# HTTP->HTTPS redirect and the TLS certificate are handled by the gateways module.

resource "kubernetes_manifest" "target_group_configuration" {
  manifest = {
    apiVersion = "gateway.k8s.aws/v1"
    kind       = "TargetGroupConfiguration"
    metadata = {
      name      = var.name
      namespace = kubernetes_namespace_v1.app.metadata[0].name
    }
    spec = {
      targetReference = {
        group = ""
        kind  = "Service"
        name  = kubernetes_service_v1.app.metadata[0].name
      }
      defaultConfiguration = {
        targetType = "ip" # pods on containerPort directly
        protocol   = "HTTP"
        healthCheckConfig = {
          healthCheckProtocol = "HTTP"
          healthCheckPath     = var.health_check_path
          matcher             = { httpCode = "200-399" }
        }
      }
    }
  }
}

resource "kubernetes_manifest" "http_route" {
  depends_on = [kubernetes_manifest.target_group_configuration]

  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = var.name
      namespace = kubernetes_namespace_v1.app.metadata[0].name
    }
    spec = {
      parentRefs = [var.gateway_parent_ref]
      hostnames  = [var.hostname]
      rules = [
        {
          matches = [{ path = { type = "PathPrefix", value = "/" } }]
          backendRefs = [
            {
              group  = ""
              kind   = "Service"
              name   = kubernetes_service_v1.app.metadata[0].name
              port   = var.service_port
              weight = 1
            }
          ]
        }
      ]
    }
  }
}
