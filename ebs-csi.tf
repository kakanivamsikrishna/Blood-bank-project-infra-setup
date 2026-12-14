
resource "aws_eks_addon" "pod_identity" {
  cluster_name = aws_eks_cluster.my-eks-cluster.name
  addon_name   = "eks-pod-identity-agent"
  depends_on = [
    aws_eks_node_group.my-eks-node-group
  ]
}

resource "aws_iam_role" "ebs_csi_role" {
  name = "eks-ebs-csi-driver-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "pods.eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ebs_csi_policy" {
  role       = aws_iam_role.ebs_csi_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name    = aws_eks_cluster.my-eks-cluster.name
  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"
  role_arn        = aws_iam_role.ebs_csi_role.arn
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name = aws_eks_cluster.my-eks-cluster.name
  addon_name   = "aws-ebs-csi-driver"

  depends_on = [
    aws_eks_addon.pod_identity,
    aws_eks_pod_identity_association.ebs_csi,
    aws_iam_role_policy_attachment.ebs_csi_policy,
  ]
}