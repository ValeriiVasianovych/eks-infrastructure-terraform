resource "kubernetes_service_v1" "app" {
  metadata {
    name      = var.name
    namespace = kubernetes_namespace_v1.app.metadata[0].name
    labels    = local.labels
  }

  spec {
    type     = "ClusterIP"
    selector = local.selector

    port {
      name        = "http"
      port        = var.service_port
      protocol    = "TCP"
      target_port = "http"
    }
  }
}
