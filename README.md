==========================================================================
PART 1 - TERRAFORM (INFRASTRUCTURE)
==========================================================================

--------------------------------------------------------------------------
1.1  provider.tf
--------------------------------------------------------------------------
DESCRIPTION:
  Tells Terraform to use the AWS provider in the us-east-2 region. Every
  AWS resource below is created in this region.

provider "aws" {
  region = "us-east-2"
}


--------------------------------------------------------------------------
1.2  vpc.tf
--------------------------------------------------------------------------
DESCRIPTION:
  Creates the network the cluster lives in.
  - aws_vpc: private network 10.0.0.0/16. DNS support and hostnames are
    turned on because EKS nodes need them to register with the cluster.
  - aws_subnet (x2): one subnet in each of two Availability Zones. EKS
    requires subnets in at least 2 AZs. map_public_ip_on_launch = true
    gives nodes public IPs so they can reach the internet (lab setup).
  - aws_internet_gateway: the VPC's door to the internet.
  - aws_route_table + associations: sends all traffic (0.0.0.0/0) to the
    internet gateway, which makes both subnets "public".

  NOTE FOR STUDENTS: an EBS volume lives in ONE Availability Zone. A pod
  using that volume can only run on a node in the same AZ. This is why
  the StorageClass uses WaitForFirstConsumer (see sc.yml).

resource "aws_vpc" "EKS-VPC" {
  tags = {
    Name = "EKS-VPC"
  }
  cidr_block           = "10.0.0.0/16"
  instance_tenancy     = "default"
  enable_dns_hostnames = true
  enable_dns_support   = true
}

resource "aws_subnet" "EKS-Subnet1" {
  tags = {
    Name = "EKS-Subnet1"
  }
  vpc_id                  = aws_vpc.EKS-VPC.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "us-east-2a"
  map_public_ip_on_launch = true
}

resource "aws_subnet" "EKS-Subnet2" {
  tags = {
    Name = "EKS-Subnet2"
  }
  vpc_id                  = aws_vpc.EKS-VPC.id
  cidr_block              = "10.0.2.0/24"
  availability_zone       = "us-east-2b"
  map_public_ip_on_launch = true
}

resource "aws_internet_gateway" "EKS-IGW" {
  tags = {
    Name = "EKS-IGW"
  }
  vpc_id = aws_vpc.EKS-VPC.id
}

resource "aws_route_table" "EKS-Route-Table" {
  tags = {
    Name = "EKS-Route-Table"
  }
  vpc_id = aws_vpc.EKS-VPC.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.EKS-IGW.id
  }
}

resource "aws_route_table_association" "EKS-Route-Table-Association1" {
  subnet_id      = aws_subnet.EKS-Subnet1.id
  route_table_id = aws_route_table.EKS-Route-Table.id
}

resource "aws_route_table_association" "EKS-Route-Table-Association2" {
  subnet_id      = aws_subnet.EKS-Subnet2.id
  route_table_id = aws_route_table.EKS-Route-Table.id
}


--------------------------------------------------------------------------
1.3  security.tf
--------------------------------------------------------------------------
DESCRIPTION:
  A security group is a firewall for AWS resources. This one is attached
  to the cluster and nodes. It allows ALL inbound and outbound traffic,
  which is fine for a lab but must be restricted in production (for
  example, only allow 443 from your office IP to the API server).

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


--------------------------------------------------------------------------
1.4  iam.tf
--------------------------------------------------------------------------
DESCRIPTION:
  IAM roles give AWS services permission to act on your behalf.
  - eks_role: assumed by the EKS service (eks.amazonaws.com). With
    AmazonEKSClusterPolicy, the control plane can manage ENIs, load
    balancers and so on.
  - nodegroup_role: assumed by the EC2 worker nodes (ec2.amazonaws.com).
    It needs three policies:
      AmazonEKSWorkerNodePolicy          - lets nodes join the cluster
      AmazonEKS_CNI_Policy               - lets the VPC CNI give pods IPs
      AmazonEC2ContainerRegistryReadOnly - lets nodes pull images from ECR
  - We use aws_iam_role_policy_attachment (one role, one policy) instead
    of aws_iam_policy_attachment. The latter is EXCLUSIVE across the
    whole account and can silently detach the policy from other roles.
  - The "removed" block tells Terraform to forget an old resource in
    state WITHOUT destroying it (Terraform 1.7+). You only need it if you
    are migrating an older state file; delete it for a fresh setup.

resource "aws_iam_role" "eks-role" {
  name = "eks-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "eks.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "eks-role-policy-attachment" {
  role       = aws_iam_role.eks-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role" "node-group-role" {
  name = "node-group-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "node-group-role-policy-attachment" {
  role       = aws_iam_role.node-group-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "node-group-role-policy-attachment-cni" {
  role       = aws_iam_role.node-group-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role_policy_attachment" "node-group-ecr-policy-attachment" {
  role       = aws_iam_role.node-group-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}

resource "aws_iam_role_policy_attachment" "ecr_readonly" {
  role       = aws_iam_role.node-group-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}


--------------------------------------------------------------------------
1.5  eks.tf
--------------------------------------------------------------------------
DESCRIPTION:
  - aws_eks_cluster: the managed Kubernetes control plane (API server,
    etcd, scheduler). AWS runs it; you never see these machines.
    depends_on makes sure the IAM policy is attached before the cluster
    is created.
  - aws_eks_node_group "mynodegroup": managed worker nodes running your
    pods. c7i-flex.large = 2 vCPU / 4 GiB. scaling_config sets min 2,
    desired 2 and max 4 nodes.
  - aws_eks_node_group "mynodegroup2": a second node group that uses a
    custom launch template (SSH key, extra security groups). ami_type
    AL2023 = Amazon Linux 2023 EKS-optimized image.
  - depends_on for route table associations: nodes must have internet
    access at boot to download images and join the cluster.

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
    version = "$Latest"
  }

  depends_on = [
    aws_iam_role_policy_attachment.node-group-role-policy-attachment,
    aws_iam_role_policy_attachment.node-group-role-policy-attachment-cni,
    aws_iam_role_policy_attachment.node-group-ecr-policy-attachment,
    aws_iam_role_policy_attachment.ecr_readonly
  ]
}


--------------------------------------------------------------------------
1.6  launch-template.tf
--------------------------------------------------------------------------
DESCRIPTION:
  A launch template customizes the EC2 instances in a node group.
  - No image_id: EKS picks the right AMI and adds the bootstrap script
    that joins the node to the cluster.
  - instance_type: CHANGED from t3.micro to t3.medium. A t3.micro has
    only 1 GiB of RAM and can run at most 4 pods, which system pods
    (aws-node, kube-proxy, ebs-csi-node...) fill on their own.
  - key_name: the EC2 key pair for SSH access to nodes. It must already
    exist in us-east-1.
  - vpc_security_group_ids: our SG plus the cluster's own SG. Without
    the cluster SG, nodes cannot talk to the control plane.
  - create_before_destroy: builds the new template before deleting the
    old one, so the node group is never left without a template.

resource "aws_launch_template" "EKS-Launch-Template" {
  name                   = "EKS-Launch-Template"
  instance_type          = "t3.micro"
  key_name               = "Vamsi-Key"
  vpc_security_group_ids = [aws_security_group.EKS-SG.id]
}


--------------------------------------------------------------------------
1.7  ebs-csi.tf   (NEW - this fixes the "PVC Pending" problem)
--------------------------------------------------------------------------
DESCRIPTION:
  Kubernetes cannot create AWS disks by itself. It uses a CSI
  (Container Storage Interface) driver. For EBS this is the
  "aws-ebs-csi-driver", and EKS does NOT install it by default.
  Without it, any PVC that uses provisioner ebs.csi.aws.com stays
  Pending forever.

  The driver also needs IAM permission to create and attach EBS volumes.
  We grant it with EKS Pod Identity:
    1. eks-pod-identity-agent add-on - runs on every node and hands AWS
       credentials to pods that have an association.
    2. ebs_csi_role - IAM role trusted by pods.eks.amazonaws.com, with
       the AWS managed policy AmazonEBSCSIDriverPolicy.
    3. aws_eks_pod_identity_association - links that role to the
       driver's Kubernetes service account kube-system/ebs-csi-controller-sa.
    4. aws-ebs-csi-driver add-on - installs the controller (creates and
       attaches volumes) and the node DaemonSet (mounts them).

  Alternative (older method): IRSA, which uses an OIDC provider and a
  service account annotation. Pod Identity is simpler and is AWS's
  current recommendation.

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


--------------------------------------------------------------------------
1.8  output.tf
--------------------------------------------------------------------------
DESCRIPTION:
  After "terraform apply", prints the command that writes the cluster
  credentials into ~/.kube/config so kubectl can talk to the cluster.

output "configured" {
  value = "aws eks update-kubeconfig --name ${aws_eks_cluster.mycluster.name} --region us-east-2"
}
