resource "kubernetes_namespace_v1" "app" {
  metadata {
    name = var.name

    # Lets the HTTPRoute attach to the external Gateway
    labels = merge(local.labels, var.route_namespace_labels)
  }
}
