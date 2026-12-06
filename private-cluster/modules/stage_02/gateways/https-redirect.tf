resource "kubernetes_manifest" "https_redirect" {
  depends_on = [kubernetes_manifest.gateway_external]

  manifest = {
    apiVersion = "gateway.networking.k8s.io/v1"
    kind       = "HTTPRoute"
    metadata = {
      name      = "https-redirect"
      namespace = local.namespace
    }
    spec = {
      parentRefs = [
        {
          group       = "gateway.networking.k8s.io"
          kind        = "Gateway"
          name        = local.external_gateway_name
          namespace   = local.namespace
          sectionName = "http"
        }
      ]
      rules = [
        {
          matches = [{ path = { type = "PathPrefix", value = "/" } }]
          filters = [
            {
              type = "RequestRedirect"
              requestRedirect = {
                scheme     = "https"
                port       = 443
                statusCode = 301
              }
            }
          ]
        }
      ]
    }
  }
}
