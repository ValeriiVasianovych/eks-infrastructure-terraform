locals {
  labels = {
    "app.kubernetes.io/name"       = var.name
    "app.kubernetes.io/managed-by" = "terraform"
  }

  selector = {
    "app.kubernetes.io/name" = var.name
  }
}
