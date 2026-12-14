
resource "aws_eks_cluster" "my-eks-cluster" {
  name     = "my-eks-cluster"
  role_arn = aws_iam_role.eks-role.arn
  version  = "1.37"

  vpc_config {
    subnet_ids = [
      aws_subnet.EKS-Subnet1.id,
      aws_subnet.EKS-Subnet2.id
    ]
    security_group_ids = [aws_security_group.EKS-SG.id]
  }

  depends_on = [
    aws_iam_role_policy_attachment.eks-role-policy-attachment
  ]
}

resource "aws_eks_node_group" "my-eks-node-group" {
  cluster_name    = aws_eks_cluster.my-eks-cluster.name
  node_group_name = "my-eks-node-group"
  node_role_arn   = aws_iam_role.node-group-role.arn

  subnet_ids = [
    aws_subnet.EKS-Subnet1.id,
    aws_subnet.EKS-Subnet2.id
  ]

  scaling_config {
    desired_size = 2
    max_size     = 3
    min_size     = 1
  }

   launch_template {
    id      = aws_launch_template.EKS-Launch-Template.id
    version = aws_launch_template.EKS-Launch-Template.latest_version
  }

  depends_on = [
    aws_iam_role_policy_attachment.node-group-role-policy-attachment,
    aws_iam_role_policy_attachment.node-group-role-policy-attachment-cni,
    aws_iam_role_policy_attachment.node-group-ecr-policy-attachment,
    aws_iam_role_policy_attachment.ecr_readonly
  ]
}
