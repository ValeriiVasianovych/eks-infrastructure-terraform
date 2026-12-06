# Private EKS Cluster (private-by-default)

Terraform code for an Amazon EKS platform that has **no public administrative surface**:

- the Kubernetes API endpoint is private only,
- worker nodes sit in private subnets without public IPs,
- Grafana and Prometheus sit behind an **internal** ALB with private DNS names,
- public applications sit behind an **internet-facing** ALB with HTTPS (wildcard ACM certificate),
- both ALBs are managed through the **Kubernetes Gateway API** (AWS Load Balancer Controller), not Ingress,
- operators get in through **AWS Client VPN** with mutual TLS (certificate) authentication.

Two environments (`dev`, `prod`) are deployed from the same modules in two stages.

![Network architecture](project-scheme.png)

---

## Contents

1. [Architecture](#1-architecture)
2. [Traffic flows and access model](#2-traffic-flows-and-access-model)
3. [Directory structure](#3-directory-structure)
4. [Modules](#4-modules)
5. [Environments](#5-environments)
6. [Prerequisites](#6-prerequisites)
7. [Deployment step by step](#7-deployment-step-by-step)
8. [Day-2 operations](#8-day-2-operations)
9. [Destroying the environment](#9-destroying-the-environment)
10. [Known issues](#10-known-issues)

---

## 1. Architecture

| Layer | What is created |
|---|---|
| Network | VPC `10.0.0.0/16` in 2 AZs; public subnets `10.0.10.0/24`, `10.0.11.0/24`; private subnets `10.0.20.0/24`, `10.0.21.0/24`; Internet Gateway; one NAT Gateway + Elastic IP per AZ |
| Access | AWS Client VPN endpoint (UDP 443, client pool `172.16.0.0/22`, split tunnel, DNS `10.0.0.2`), certificate auth via ACM, connection logs in CloudWatch (30 days) |
| Kubernetes | EKS 1.33, **private endpoint only**, authentication mode `API` (access entries), managed node group in private subnets |
| Add-ons | VPC CNI, CoreDNS, kube-proxy, EKS Pod Identity Agent, Metrics Server, EBS CSI Driver |
| Controllers | AWS Load Balancer Controller with Gateway API (CRDs + GatewayClass `aws-alb`), Cluster Autoscaler (both use EKS Pod Identity) |
| Load balancing | Gateway `internal` → internal ALB (HTTP, VPN only); Gateway `external` → internet-facing ALB (HTTP→HTTPS redirect, HTTPS with a wildcard ACM certificate) |
| Storage | Default StorageClass `gp3` (EBS CSI, `WaitForFirstConsumer`, volume expansion) |
| Monitoring | `kube-prometheus-stack` (Prometheus, Grafana, node-exporter) in namespace `monitoring` |
| Applications | `app` module: Deployment + Service + HTTPRoute, published as `https://<name>.<env>.<zone>` |
| DNS | Existing **public** zone (looked up) + Route 53 **private** zone with the same name (split-horizon) associated with the VPC |
| State | S3 backend, encrypted, native S3 locking (`use_lockfile = true`) |

### Security zones

```mermaid
flowchart LR
    subgraph INET["Internet (untrusted)"]
        OP["Operator<br/>OpenVPN client + client cert"]
        ANY["Any host"]
    end

    subgraph AWS["AWS region"]
        subgraph VPC["VPC 10.0.0.0/16 (2 AZ)"]
            subgraph PUB["Public subnets"]
                NAT["NAT Gateway x2"]
                PALB["Internet-facing ALB<br/>Gateway external, HTTPS 443"]
            end
            subgraph PRIV["Private subnets"]
                VPN["Client VPN ENIs<br/>SG client-vpn"]
                API["EKS API<br/>private endpoint"]
                IALB["Internal ALB<br/>Gateway internal, HTTP 80"]
                NODES["Node group<br/>Grafana, Prometheus,<br/>controllers, apps"]
            end
        end
        MGD["Managed services<br/>EKS control plane, IAM, ACM,<br/>Route 53, CloudWatch, S3, ECR"]
    end

    OP -- "(1) UDP 443, mTLS" --> VPN
    VPN -- "(2) TCP 443" --> API
    VPN -- "(3) TCP 80" --> IALB
    IALB -- "pod IPs" --> NODES
    ANY -- "(4) HTTPS 443" --> PALB
    PALB -- "pod IPs" --> NODES
    NODES -- "(5) egress only" --> NAT
    ANY -. "no route: no public API, no public node IPs" .-x API
```

---

## 2. Traffic flows and access model

| # | Flow | How it is protected |
|---|---|---|
| 1 | Operator → Client VPN | Mutual TLS: server and client certificates from ACM. Only VPC traffic goes through the tunnel (split tunnel). Every connection is logged to CloudWatch Logs. |
| 2 | VPN → Kubernetes API | `endpoint_public_access = false`. Port 443 accepts traffic only from SG `client-vpn`. Users authenticate with IAM (`aws eks get-token`) and EKS access entries. |
| 3 | VPN → Grafana / Prometheus | Gateway `internal` → internal ALB whose SG allows HTTP 80 only from SG `client-vpn`. Hostnames exist only in the private Route 53 zone. Only namespaces labeled `gateway-access/internal=true` can attach routes. |
| 4 | Internet → application | Gateway `external` → internet-facing ALB (SG: 80/443 from `0.0.0.0/0`). Port 80 only redirects to HTTPS; port 443 terminates TLS with the wildcard certificate `*.<env>.<zone>`. Only namespaces labeled `gateway-access/external=true` can attach routes, and only for hostnames under `*.<env>.<zone>`. |
| 5 | Nodes → Internet | Nodes have no public IPs; image pulls, Helm charts and AWS API calls go through the NAT Gateway in the same AZ. |

Security groups are managed by Terraform (`manageBackendSecurityGroupRules: false` in each `LoadBalancerConfiguration`), so the Load Balancer Controller never opens extra ports by itself.

```mermaid
sequenceDiagram
    autonumber
    actor Op as Operator
    participant VPN as AWS Client VPN
    participant DNS as VPC resolver 10.0.0.2
    participant API as EKS API (private)
    participant ALB as Internal ALB
    participant G as Grafana pod

    Op->>VPN: TLS handshake with client certificate
    VPN-->>Op: IP from 172.16.0.0/22, DNS 10.0.0.2, route to 10.0.0.0/16
    Op->>API: kubectl (IAM token) over TCP 443
    API-->>Op: response
    Op->>DNS: resolve grafana.dev.internal.example.com
    DNS-->>Op: internal ALB address (private zone)
    Op->>ALB: HTTP 80
    ALB->>G: forward to pod IP
```

---

## 3. Directory structure

```text
private-cluster/
├── project-scheme.png              # network diagram
├── env/
│   ├── dev/
│   │   ├── stage-01/               # VPC, VPN, SGs, EKS, add-ons, controllers, Gateway API base
│   │   │   ├── main.tf             # required providers, backend, providers, module calls
│   │   │   ├── variables.tf        # inputs + locals (sizes, versions)
│   │   │   ├── outputs.tf          # consumed by stage-02 via remote state
│   │   │   ├── datasource.tf
│   │   │   └── terraform.tfvars
│   │   └── stage-02/               # Gateways (ALBs), DNS, certificate, monitoring, apps
│   └── prod/                       # same layout, bigger node group
└── modules/
    ├── stage_01/
    │   ├── vpc/                    # VPC, subnets, IGW, NAT, routes
    │   ├── client-vpn/             # Client VPN endpoint, SG, logs, routes
    │   ├── security/               # SGs for internal and public ALB
    │   ├── eks/                    # cluster, node group, IAM, add-ons, SG rules
    │   ├── ebs-csi-driver/         # EBS CSI add-on, Pod Identity, gp3 StorageClass
    │   ├── cluster-autoscaler/     # Helm release + Pod Identity role
    │   └── lb-controller/          # Helm release, Pod Identity role, Gateway API CRDs + GatewayClass
    └── stage_02/
        ├── gateways/               # Gateways internal/external, private zone, wildcard ACM, redirect
        ├── monitoring/             # kube-prometheus-stack, HTTPRoutes, private DNS records
        └── app/                    # Deployment, Service, HTTPRoute, DNS records (public + private)
```

---

## 4. Modules

### Stage 01 – infrastructure

| Module | Resources | Notes |
|---|---|---|
| `vpc` | `aws_vpc`, 2 public + 2 private subnets, IGW, 2 NAT GW + EIP, route tables | Subnets tagged `kubernetes.io/role/elb` / `internal-elb` for ALB discovery |
| `client-vpn` | `aws_ec2_client_vpn_endpoint`, network associations (both private subnets), authorization rule for the VPC CIDR, route to the DNS resolver, SG, CloudWatch log group | Preconditions check that both ACM certificates are in the same region as the endpoint |
| `security` | SG `alb-internal` (80 from VPN SG), SG `alb-public` (80/443 from Internet) | Egress of both SGs limited to the VPC CIDR |
| `eks` | Cluster, node group, IAM roles, OIDC provider, access entry for the CI/CD role, EKS add-ons, SG rules (VPN → API 443, ALBs → pods) | `endpoint_private_access = true`, `endpoint_public_access = false` |
| `ebs-csi-driver` | EBS CSI add-on, Pod Identity role (+ KMS permissions), `gp3` default StorageClass | Removes the default flag from the built-in `gp2` class |
| `cluster-autoscaler` | Helm chart `cluster-autoscaler`, Pod Identity role | Auto-discovers the node group by cluster name |
| `lb-controller` | Helm chart `aws-load-balancer-controller` (`skip_crds = true`), Pod Identity role, Gateway API CRDs, GatewayClass `aws-alb` | CRDs are downloaded from the pinned releases (`gateway_api_version`, `lb_controller_version`) and applied with the `alekc/kubectl` provider **before** the controller starts – it enables its Gateway controllers only if the CRDs exist at startup |

### Stage 02 – load balancing, DNS and workloads

`gateways` – shared entry points (namespace `gateway`):

| Resource | Purpose |
|---|---|
| `aws_route53_zone.private` | Private zone with the same name as the public one, associated with the VPC (split-horizon) |
| `data.aws_route53_zone.public` | Existing public zone: ACM validation and public records |
| `aws_acm_certificate` `wildcard` + validation | `*.<env>.<zone>`, DNS-validated; the Gateway gets the ARN only after it is issued |
| `LoadBalancerConfiguration` `internal` / `external` | ALB settings: name, scheme, subnets, SG, TLS listener, tags |
| `Gateway` `internal` | Internal ALB `<cluster>-gw-int`, listener `http:80` |
| `Gateway` `external` | Internet-facing ALB `<cluster>-gw-ext`, listeners `http:80` and `https:443` |
| `HTTPRoute` `https-redirect` | HTTP 80 → 301 HTTPS for every public host |

`monitoring` – Grafana and Prometheus on the internal Gateway:

| Resource | Purpose |
|---|---|
| `helm_release.kube-prometheus-stack` | Prometheus (10-day retention, 20 GiB `gp3` PVC), Grafana (20 GiB PVC), node-exporter |
| `TargetGroupConfiguration` + `HTTPRoute` `grafana` / `prometheus` | Target type `ip`, health checks `/api/health` and `/-/healthy`, host-based routing |
| `aws_route53_record` `grafana` / `prometheus` | `grafana.<env>.internal.<zone>`, `prometheus.<env>.internal.<zone>` → internal ALB (private zone) |

`app` – a public application on the external Gateway:

| Resource | Purpose |
|---|---|
| `kubernetes_namespace_v1` | Namespace labeled `gateway-access/external=true` |
| `kubernetes_deployment_v1` + `kubernetes_service_v1` | Pods (readiness probe, requests/limits) behind a ClusterIP Service |
| `TargetGroupConfiguration` + `HTTPRoute` | Target type `ip`, route on the `https` listener for `<name>.<env>.<zone>` |
| `aws_route53_record` `public` / `private` | Same alias in both zones, so the name also resolves over the VPN |

### How stages are connected

```mermaid
flowchart TB
    S1["stage-01<br/>terraform apply"] -->|writes| ST1[("S3<br/>private/ENV/stage-01/infra.tfstate")]
    ST1 -->|terraform_remote_state| S2["stage-02<br/>terraform apply"]
    S2 -->|writes| ST2[("S3<br/>private/ENV/stage-02/infra.tfstate")]
    ST1 -. "VPC ID, private + public subnet IDs,<br/>cluster name and endpoint,<br/>internal + external ALB SG IDs,<br/>GatewayClass name" .-> S2
```

---

## 5. Environments

| Setting | dev | prod |
|---|---|---|
| Region (`terraform.tfvars`) | `us-east-1` | `eu-central-1` |
| Kubernetes version | 1.33 | 1.33 |
| Instance type | `t3.small` | `t3.medium` |
| Nodes min / desired / max | 2 / 2 / 10 | 4 / 4 / 12 |
| Capacity type | On-Demand | On-Demand |
| State keys | `aws-eks-automation/private/dev/stage-0X/infra.tfstate` | `aws-eks-automation/private/prod/stage-0X/infra.tfstate` |

Versions are pinned in `env/<env>/stage-01/variables.tf` (`locals`):

| Component | Version |
|---|---|
| CoreDNS / kube-proxy / VPC CNI | `v1.12.4-eksbuild.1` / `v1.33.3-eksbuild.6` / `v1.20.2-eksbuild.1` |
| Pod Identity Agent / Metrics Server / EBS CSI | `v1.3.8-eksbuild.2` / `v0.8.0-eksbuild.2` / `v1.50.1-eksbuild.1` |
| Cluster Autoscaler chart / LB Controller chart | `9.52.1` / `3.6.3` |
| Gateway API CRDs (`gateway_api_version`, lb-controller module) | `v1.6.0` |
| kube-prometheus-stack chart (stage-02) | `75.15.0` |

---

## 6. Prerequisites

- Terraform `>= 1.5.7` (prod pins AWS provider `>= 6.59`)
- AWS CLI v2, `kubectl`, `helm`
- An OpenVPN-compatible client (AWS VPN Client or OpenVPN Connect)
- An S3 bucket for Terraform state (the code uses `terraform-states-vv` in `us-east-1`)
- A **public** Route 53 hosted zone (only looked up); stage-02 creates a private zone with the same name, the wildcard certificate and the records
- An IAM role for automation (for example a GitHub Actions role); it gets an EKS access entry
- Server and client certificates for Client VPN imported into ACM **in the same region as the environment**

---

## 7. Deployment step by step

The Kubernetes API is private, so Terraform can only manage Kubernetes and Helm resources from inside the VPC. Deployment therefore goes in this order: **network and VPN first → connect to VPN → the rest**.

```mermaid
flowchart LR
    A["Step 1<br/>VPN certificates<br/>→ ACM"] --> B["Step 2<br/>terraform.tfvars"]
    B --> C["Step 3<br/>stage-01 targeted apply:<br/>VPC, VPN, SGs, EKS"]
    C --> D["Step 4<br/>connect to<br/>Client VPN"]
    D --> E["Step 5<br/>stage-01 full apply:<br/>add-ons, Helm"]
    E --> F["Step 6<br/>kubeconfig<br/>+ checks"]
    F --> G["Step 7<br/>stage-02 apply:<br/>gateways, monitoring, app"]
    G --> H["Step 8<br/>open Grafana<br/>and the app"]
```

### Step 1 – Create VPN certificates and import them into ACM

Use [easy-rsa](https://github.com/OpenVPN/easy-rsa) to create a CA, a server certificate and a client certificate:

```bash
git clone https://github.com/OpenVPN/easy-rsa.git
cd easy-rsa/easyrsa3
./easyrsa init-pki
./easyrsa build-ca nopass
./easyrsa --san=DNS:server build-server-full server nopass
./easyrsa build-client-full client1.vpn.local nopass
```

Import both into ACM in the environment's region (`us-east-1` for dev):

```bash
aws acm import-certificate --region us-east-1 \
  --certificate fileb://pki/issued/server.crt \
  --private-key fileb://pki/private/server.key \
  --certificate-chain fileb://pki/ca.crt

aws acm import-certificate --region us-east-1 \
  --certificate fileb://pki/issued/client1.vpn.local.crt \
  --private-key fileb://pki/private/client1.vpn.local.key \
  --certificate-chain fileb://pki/ca.crt
```

Note both ARNs. Keep `client1.vpn.local.crt` and `.key` for the VPN profile in step 4.

### Step 2 – Fill in `terraform.tfvars`

`env/dev/stage-01/terraform.tfvars`:

```hcl
automation_role_arn = "arn:aws:iam::<account-id>:role/<ci-role>"
env                 = "dev"
prefix_name         = "incubator-lab"
region              = "us-east-1"

vpn_server_cert_arn = "arn:aws:acm:us-east-1:<account-id>:certificate/<server-cert-id>"
vpn_client_cert_arn = "arn:aws:acm:us-east-1:<account-id>:certificate/<client-cert-id>"
```

`env/dev/stage-02/terraform.tfvars`:

```hcl
hosted_zone_name = "example.com"
```

The cluster is named `<prefix_name>-<env>`, for example `incubator-lab-dev`.

### Step 3 – Stage 01, part 1: network, VPN and cluster

Apply only the modules that talk to AWS APIs (they do not need access to the Kubernetes API):

```bash
cd env/dev/stage-01
terraform init
terraform apply \
  -target=module.vpc \
  -target=module.client_vpn \
  -target=module.security \
  -target=module.eks
```

This takes about 15–20 minutes (EKS control plane, node group, NAT Gateways, VPN endpoint).

### Step 4 – Connect to the Client VPN

```bash
ENDPOINT_ID=$(terraform output -raw client_vpn_endpoint_id)
aws ec2 export-client-vpn-client-configuration \
  --client-vpn-endpoint-id "$ENDPOINT_ID" \
  --output text > dev-client.ovpn
```

Add the client certificate and key from step 1 at the end of `dev-client.ovpn`:

```text
<cert>
...contents of pki/issued/client1.vpn.local.crt...
</cert>
<key>
...contents of pki/private/client1.vpn.local.key...
</key>
```

Import the profile into the AWS VPN Client / OpenVPN Connect and connect. Your machine now gets an address from `172.16.0.0/22` and uses the VPC resolver `10.0.0.2`.

### Step 5 – Stage 01, part 2: add-ons and Helm releases

With the VPN connected, run a full apply. Terraform can now reach the private API endpoint and installs the EBS CSI driver, `gp3` StorageClass, Cluster Autoscaler, the Gateway API CRDs, AWS Load Balancer Controller and the GatewayClass `aws-alb`:

```bash
terraform apply
```

### Step 6 – Configure `kubectl` and check the cluster

```bash
aws eks update-kubeconfig --name incubator-lab-dev --region us-east-1
kubectl get nodes -o wide
kubectl get pods -n kube-system
kubectl get storageclass
kubectl get gatewayclass
```

Expected: nodes `Ready` with private IPs only; `aws-load-balancer-controller`, `autoscaler-*`, `ebs-csi-*` pods `Running`; `gp3 (default)`; GatewayClass `aws-alb` with `ACCEPTED=True`.

To confirm the API is not reachable from the Internet, disconnect the VPN and run `kubectl get nodes` – it should time out.

### Step 7 – Stage 02: Gateways, monitoring and the app

Still connected to the VPN:

```bash
cd ../stage-02
terraform init
terraform apply
```

Stage 02 reads the VPC, subnets, cluster, SG IDs and GatewayClass from stage-01 remote state and creates, in order: the private zone and the wildcard certificate (waits until it is issued, usually 1–5 minutes), both Gateways (= two ALBs; Terraform waits for `Programmed=True`), the HTTP→HTTPS redirect, `kube-prometheus-stack` with its routes, the app, and all DNS records.

```bash
terraform output                       # app_url, grafana_hostname, ALB DNS names
kubectl get gateway -n gateway         # internal + external, PROGRAMMED=True
kubectl get httproute -A
kubectl get pods -n monitoring
kubectl get pods -n app
```

### Step 8 – Open Grafana, Prometheus and the app

Over the VPN:

- `http://grafana.dev.internal.example.com`
- `http://prometheus.dev.internal.example.com`

From anywhere (and over the VPN):

- `https://app.dev.example.com` (`http://` redirects to `https://`)

User `admin`; the password is generated randomly by the Grafana chart on first install and stored only in the cluster:

```bash
kubectl get secret -n monitoring kube-prometheus-stack-grafana \
  -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

### Production

Repeat steps 1–8 in `env/prod/...`, with certificates imported in the prod region and a separate VPN profile.

---

## 8. Day-2 operations

| Task | How |
|---|---|
| Change node group size | Edit `min_size` / `max_size` in `env/<env>/stage-01/variables.tf`, then `terraform apply`. `desired_size` is ignored after creation – Cluster Autoscaler owns it. |
| Upgrade Kubernetes | Bump `cluster_version` and the add-on versions in `locals`, apply stage-01 (nodes roll with `max_unavailable = 1`). |
| Add an operator | Issue a new client certificate from the same CA (`./easyrsa build-client-full <name> nopass`) and give them their own `.ovpn` profile. |
| Review VPN connections | CloudWatch log group `/aws/client-vpn/<prefix>-<env>`, stream `connections`. |
| Expose a public app | Add another `module "app"` call in `env/<env>/stage-02/main.tf` with its own `name`, `image` and `hostname = "<name>.${module.gateways.base_domain}"`. The wildcard certificate and the redirect already cover it. Outside Terraform: an `HTTPRoute` with `parentRefs` = Gateway `external` (namespace `gateway`, `sectionName: https`) from a namespace labeled `gateway-access/external=true`. |
| Expose an internal (VPN-only) service | `HTTPRoute` on Gateway `internal` (`sectionName: http`) from a namespace labeled `gateway-access/internal=true`, plus a record in the private zone (see the `monitoring` module). |
| Upgrade LB Controller / Gateway API | Bump `lb_controller_version` (stage-01 `locals`) or `gateway_api_version` (lb-controller module). The CRDs of the matching versions are applied on the next stage-01 apply. Compare the IAM policy in `lbc-controller.tf` with the upstream `docs/install/iam_policy.json` of the new version. |

---

## 9. Destroying the environment

Destroy in reverse order, while connected to the VPN. Kubernetes-level resources must go first: Terraform has no dependency between the Helm releases and the VPN endpoint, so a plain destroy could remove the VPN while it still needs the API.

```bash
# 1. Gateways (both ALBs), monitoring, app, certificate, private zone and records
cd env/dev/stage-02
terraform destroy

# 2. Helm releases and Kubernetes objects (needs the API, so the VPN must be up)
cd ../stage-01
terraform destroy \
  -target=module.lb-controller \
  -target=module.cluster-autoscaler \
  -target=module.ebs-csi-driver

# 3. Everything else: EKS, VPN, NAT, VPC
terraform destroy
```

---

## 10. Known issues

- **Internal ALB uses HTTP** – traffic is encrypted only inside the VPN tunnel; inside the VPC (VPN endpoint → ALB → pod) it is plain HTTP. To add TLS, add the SAN `*.<env>.internal.<zone>` to the wildcard certificate and an `HTTPS:443` listener to the internal `LoadBalancerConfiguration` and Gateway.
- **Order of stages matters** – stage-02 uses `kubernetes_manifest`, which needs the Gateway API CRDs at plan time, so stage-01 must be applied first. On destroy, stage-02 goes first: the controller must still be running to delete the ALBs, otherwise Gateways stay stuck on their finalizers and the ALBs are orphaned.
- **Split-horizon DNS** – inside the VPC (and over the VPN) the private zone fully shadows the public one. Every public name that must also work over the VPN needs a record in both zones (the `app` module does this).
