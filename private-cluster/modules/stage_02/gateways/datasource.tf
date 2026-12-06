data "aws_lb" "internal" {
  depends_on = [kubernetes_manifest.gateway_internal]

  name = local.internal_alb_name
}

data "aws_lb" "external" {
  depends_on = [kubernetes_manifest.gateway_external]

  name = local.external_alb_name
}
