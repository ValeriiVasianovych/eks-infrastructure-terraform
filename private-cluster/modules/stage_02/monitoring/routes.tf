# Grafana and Prometheus on the internal Gateway (HTTP, VPN only).
# Replaces the former Ingress objects (group "internal").

# Target group settings per Service (Ingress: target-type, healthcheck-*)
resource "kubernetes_manifest" "target_group_configuration" {
  for_each = local.routes

  depends_on = [helm_release.kube-prometheus-stack]

  manifest = {
    apiVersion = "gateway.k8s.aws/v1"
    kind       = "TargetGroupConfiguration"
    metadata = {
      name      = each.value.service_name
      namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
    }
    spec = {
      targetReference = {
        group = ""
        kind  = "Service"
        name  = each.value.service_name
      }
      defaultConfiguration = {
        targetType = "ip" # pods directly (default would be instance/NodePort)
        protocol   = "HTTP"
        healthCheckConfig = {
          healthCheckProtocol = "HTTP"
          healthCheckPath     = each.value.health_check_path
          matcher             = { httpCode = "200-399" }
        }
      }
    }
  }
}

# Host-based routing (Ingress: spec.rules)
resource "kubernetes_manifest" "http_route" {
  for_each = local.routes

  depends_on = [kubernetes_manifest.target_group_configuration]

  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = each.key
      namespace = kubernetes_namespace_v1.monitoring.metadata[0].name
    }
    spec = {
      parentRefs = [var.gateway_parent_ref]
      hostnames  = [each.value.hostname]
      rules = [
        {
          matches = [{ path = { type = "PathPrefix", value = "/" } }]
          backendRefs = [
            {
              group  = ""
              kind   = "Service"
              name   = each.value.service_name
              port   = each.value.service_port
              weight = 1
            }
          ]
        }
      ]
    }
  }
}
