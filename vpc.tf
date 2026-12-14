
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