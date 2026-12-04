
# 1. Create Kubernetes namespace

resource "kubernetes_manifest" "namespace" {
  manifest = yamldecode(
    file("${path.module}/../../kubernetes/namespace.yml")
  )
}

# 2. Deploy Secure Vault application

resource "kubernetes_manifest" "backend_deployment" {
  manifest = yamldecode(
    templatefile(
      "${path.module}/../../kubernetes/backend/deployment.yml",
      {
        image_uri = "${var.ecr_repository_url}:${var.image_tag}"
      }
    )
  )

  depends_on = [
    kubernetes_manifest.namespace
  ]
}

# 3. Create internal Kubernetes Service

resource "kubernetes_manifest" "backend_service" {
  manifest = yamldecode(
    file("${path.module}/../../kubernetes/backend/service.yml")
  )

  depends_on = [
    kubernetes_manifest.namespace
  ]
}

resource "kubernetes_manifest" "secure_vault_ingress" {
  manifest = yamldecode(
    file("${path.module}/../../kubernetes/ingress/ingress.yaml")
  )

  depends_on = [
    helm_release.aws_load_balancer_controller
  ]
}

# ==========================================
# BACKEND HORIZONTAL POD AUTOSCALER
# ==========================================

resource "kubernetes_manifest" "backend_hpa" {
  manifest = yamldecode(
    file("${path.module}/../../kubernetes/backend/hpa.yaml")
  )

  depends_on = [
    kubernetes_manifest.backend_deployment,
    helm_release.metrics_server
  ]
}

# ==========================================
# PROMETHEUS MONITORING
# ==========================================

resource "helm_release" "prometheus" {
  name       = "prometheus"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "prometheus"
  version    = "27.20.0"
  namespace  = "monitoring"

  create_namespace = true

  values = [
    file("${path.module}/../../kubernetes/monitoring/prometheus-values.yaml")
  ]

  wait    = true
  timeout = 600

  depends_on = [
    helm_release.metrics_server
  ]
}

# ==========================================
# LOAD BALANCER CONTROLLER IAM ROLE
# ==========================================

data "aws_iam_role" "load_balancer_controller" {
  name = "secure-vault-load-balancer-controller-role"
}

# ==========================================
# LOAD BALANCER CONTROLLER SERVICE ACCOUNT
# ==========================================

resource "kubernetes_service_account_v1" "load_balancer_controller" {
  metadata {
    name      = "aws-load-balancer-controller"
    namespace = "kube-system"

    annotations = {
      "eks.amazonaws.com/role-arn" = data.aws_iam_role.load_balancer_controller.arn
    }
  }

  automount_service_account_token = true
}

# ==========================================
# AWS LOAD BALANCER CONTROLLER HELM RELEASE
# ==========================================

resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.6.3"

  namespace = "kube-system"

  values = [
    yamlencode({
      clusterName = "secure-vault-eks"
      region      = "us-east-1"
      vpcId       = "vpc-054c63aeef0dbdafd"

      serviceAccount = {
        create = false
        name   = "aws-load-balancer-controller"
      }
    })
  ]

  wait    = true
  timeout = 600

  depends_on = [
    kubernetes_service_account_v1.load_balancer_controller
  ]
}

resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  repository = "https://kubernetes-sigs.github.io/metrics-server/"
  chart      = "metrics-server"
  version    = "3.14.0"
  namespace  = "kube-system"

  wait    = true
  timeout = 300
}

