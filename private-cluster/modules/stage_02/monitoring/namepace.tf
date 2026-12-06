resource "kubernetes_namespace_v1" "monitoring" {
  metadata {
    name = "monitoring"

    # Lets HTTPRoutes from this namespace attach to the internal Gateway
    labels = var.route_namespace_labels
  }
}
