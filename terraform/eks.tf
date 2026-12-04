
resource "aws_eks_cluster" "main" {
  name     = "secure-vault-eks"
  version  = "1.36"
  role_arn = aws_iam_role.eks_cluster.arn

  vpc_config {
    subnet_ids = [
      for subnet in aws_subnet.private : subnet.id
    ]

    endpoint_private_access = true
    endpoint_public_access  = true

    # Restrict public API access to your IP.
    public_access_cidrs = [
      "117.213.200.3/32",
      "112.133.220.139/32"
    ]
  }

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true
  }

  depends_on = [
    aws_iam_role_policy_attachment.eks_cluster_policy
  ]

  tags = {
    Name        = "secure-vault-eks"
    Environment = "production"
  }
}

resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "secure-vault-workers"
  node_role_arn   = aws_iam_role.eks_node.arn

  subnet_ids = [
    for subnet in aws_subnet.private : subnet.id
  ]

  instance_types = ["t3.micro"]
  capacity_type  = "ON_DEMAND"

  scaling_config {
    desired_size = 3
    min_size     = 2
    max_size     = 5
  }

  update_config {
    max_unavailable = 1
  }

  depends_on = [
    aws_iam_role_policy_attachment.eks_worker_node,
    aws_iam_role_policy_attachment.eks_cni,
    aws_iam_role_policy_attachment.eks_ecr_read
  ]

  tags = {
    Name        = "secure-vault-workers"
    Environment = "production"
  }
}
