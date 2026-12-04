

resource "aws_iam_role" "eks_cluster" {
  name = "secure-vault-eks-cluster-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "eks.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "eks_cluster_policy" {
  role       = aws_iam_role.eks_cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role" "eks_node" {
  name = "secure-vault-eks-node-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })
}



resource "aws_iam_role_policy_attachment" "eks_worker_node" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "eks_cni" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "eks_ecr_read" {
  role       = aws_iam_role.eks_node.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_policy" "aws_load_balancer_controller" {
  name        = "AWSLoadBalancerControllerIAMPolicy"
  description = "Permissions for AWS Load Balancer Controller"

  policy = file("${path.module}/iam_policy.json")

  tags = {
    Name        = "aws-load-balancer-controller-policy"
    Environment = "production"
    Project     = "secure-vault"
  }
}


# ==========================================
# EKS OIDC PROVIDER
# ==========================================

data "aws_eks_cluster" "controller_cluster" {
  name = aws_eks_cluster.main.name
}

data "tls_certificate" "eks_oidc" {
  url = data.aws_eks_cluster.controller_cluster.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "eks" {
  url = data.aws_eks_cluster.controller_cluster.identity[0].oidc[0].issuer

  client_id_list = ["sts.amazonaws.com"]

  thumbprint_list = [
    data.tls_certificate.eks_oidc.certificates[0].sha1_fingerprint
  ]
}

# ==========================================
# LOAD BALANCER CONTROLLER IAM ROLE
# ==========================================

resource "aws_iam_role" "aws_load_balancer_controller" {
  name = "secure-vault-load-balancer-controller-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Federated = aws_iam_openid_connect_provider.eks.arn
      }

      Action = "sts:AssumeRoleWithWebIdentity"

      Condition = {
        StringEquals = {
          "${replace(
            data.aws_eks_cluster.controller_cluster.identity[0].oidc[0].issuer,
            "https://",
            ""
          )}:aud" = "sts.amazonaws.com"

          "${replace(
            data.aws_eks_cluster.controller_cluster.identity[0].oidc[0].issuer,
            "https://",
            ""
          )}:sub" = "system:serviceaccount:kube-system:aws-load-balancer-controller"
        }
      }
    }]
  })

  tags = {
    Name        = "secure-vault-load-balancer-controller"
    Environment = "production"
  }
}

# ==========================================
# ATTACH POLICY TO IAM ROLE
# ==========================================

resource "aws_iam_role_policy_attachment" "load_balancer_controller" {
  role       = aws_iam_role.aws_load_balancer_controller.name
  policy_arn = aws_iam_policy.aws_load_balancer_controller.arn
}

