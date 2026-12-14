resource "aws_launch_template" "EKS-Launch-Template" {
  name                   = "EKS-Launch-Template"
  instance_type          = "c7i-flex.large"
  key_name               = "Vamsi-Key"
  vpc_security_group_ids = [aws_security_group.EKS-SG.id]
  
}