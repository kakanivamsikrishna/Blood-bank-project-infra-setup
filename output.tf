output "configured" {
  value = "aws eks update-kubeconfig --name ${aws_eks_cluster.my-eks-cluster.name} --region us-east-2"
}