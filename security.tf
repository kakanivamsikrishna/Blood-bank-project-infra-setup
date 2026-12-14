
resource "aws_security_group" "EKS-SG" {
  name        = "EKS-SG"
  description = "Security group for EKS cluster and nodes"
  vpc_id      = aws_vpc.EKS-VPC.id

  # Allow all inbound traffic (simplest working config; tighten in production)
  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow all outbound traffic (required for nodes to reach EKS control plane)
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}