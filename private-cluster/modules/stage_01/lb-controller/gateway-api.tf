# Gateway API base layer: CRDs + GatewayClass, applied with Helm (charts/raw-manifests).
#
# CRDs are downloaded at plan time from the pinned upstream releases (no YAML kept in the repo):
#   - Gateway API standard CRDs      <- gateway_api_version
#   - AWS Load Balancer Controller   <- lb_controller_version (crds.yaml + gateway-crds.yaml of the same tag)
#
# Why Helm and why here:
#   - The helm provider tolerates an unknown cluster endpoint during plan, so a brand-new cluster can be
#     planned and created in the same run (a kubectl-style provider fails with "no configuration has been
#     provided" until the cluster exists).
#   - The controller enables its Gateway API controllers only if the CRDs exist when it starts, so the CRD
#     release is installed before helm_release.lbc_controller. The controller chart runs with skip_crds = true
#     (Helm never upgrades chart CRDs), so these releases own all CRDs and upgrade them on version bumps.
#   - The GatewayClass is a separate release: a CRD and its first object cannot go in one Helm release.

locals {
  lbc_crds_base_url = "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v${var.lb_controller_version}/helm/aws-load-balancer-controller/crds"

  crd_urls = {
    gateway-api = "https://github.com/kubernetes-sigs/gateway-api/releases/download/${var.gateway_api_version}/standard-install.yaml"
    lbc         = "${local.lbc_crds_base_url}/crds.yaml"
    lbc-gateway = "${local.lbc_crds_base_url}/gateway-crds.yaml"
  }
}

data "http" "crds" {
  for_each = local.crd_urls

  url = each.value

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "Cannot download CRDs from ${self.url} (HTTP ${self.status_code}). Check the version variables."
    }
  }
}

resource "helm_release" "gateway_api_crds" {
  chart     = "${path.module}/charts/raw-manifests"
  name      = "gateway-api-crds"
  namespace = "kube-system"

  # sensitive(): keeps ~1.3 MB of CRD YAML out of the plan output
  values = [sensitive(yamlencode({
    manifests = join("\n---\n", [for k in sort(keys(local.crd_urls)) : data.http.crds[k].response_body])
  }))]
}

# One cluster-wide class for all ALB Gateways. Scheme, subnets, SGs and certificates are set per Gateway
# through LoadBalancerConfiguration in stage-02.
resource "helm_release" "gateway_class_alb" {
  depends_on = [
    helm_release.gateway_api_crds,
    helm_release.lbc_controller,
  ]

  chart     = "${path.module}/charts/raw-manifests"
  name      = "gateway-class-alb"
  namespace = "kube-system"

  values = [yamlencode({
    manifests = yamlencode({
      apiVersion = "gateway.networking.k8s.io/v1"
      kind       = "GatewayClass"
      metadata = {
        name = var.gateway_class_name
      }
      spec = {
        controllerName = "gateway.k8s.aws/alb"
      }
    })
  })]
}
