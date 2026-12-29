data "aws_availability_zones" "available" {
  state = "available"
}

# Always resolves to the current Amazon Linux 2023 image
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Public IP of the machine running Terraform, used when ssh_cidr is not set
data "http" "my_ip" {
  url = "https://checkip.amazonaws.com"
}

locals {
  ssh_cidr = coalesce(var.ssh_cidr, "${chomp(data.http.my_ip.response_body)}/32")
}

# Two default subnets in different Availability Zones
resource "aws_default_subnet" "az1" {
  availability_zone = data.aws_availability_zones.available.names[0]
}

resource "aws_default_subnet" "az2" {
  availability_zone = data.aws_availability_zones.available.names[1]
}

# The address that stays the same when the instance is replaced
resource "aws_eip" "bastion" {
  domain = "vpc"
}

resource "aws_key_pair" "bastion" {
  key_name_prefix = "bastion-"
  public_key      = file(pathexpand(var.public_key_path))
}

resource "aws_security_group" "bastion" {
  name_prefix = "bastion-"
  description = "SSH to the bastion from one address range"
  vpc_id      = aws_default_subnet.az1.vpc_id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [local.ssh_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# IAM role that lets a new instance claim the Elastic IP
data "aws_iam_policy_document" "assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "associate_eip" {
  statement {
    actions   = ["ec2:AssociateAddress"]
    resources = ["*"]
  }
}

resource "aws_iam_role" "bastion" {
  name               = var.role_name
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

resource "aws_iam_role_policy" "associate_eip" {
  name   = "associate-eip"
  role   = aws_iam_role.bastion.id
  policy = data.aws_iam_policy_document.associate_eip.json
}

resource "aws_iam_instance_profile" "bastion" {
  name = var.role_name
  role = aws_iam_role.bastion.name
}

resource "aws_launch_template" "bastion" {
  name_prefix            = "bastion-"
  image_id               = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  key_name               = aws_key_pair.bastion.key_name
  vpc_security_group_ids = [aws_security_group.bastion.id]

  user_data = base64encode(templatefile("${path.module}/auto-assign-elastic-ip.sh", {
    allocation_id = aws_eip.bastion.id
    region        = var.region
  }))

  iam_instance_profile {
    arn = aws_iam_instance_profile.bastion.arn
  }

  # Require IMDSv2
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }
}

# Keeps exactly one bastion running and replaces it if it stops
resource "aws_autoscaling_group" "bastion" {
  name_prefix         = "bastion-"
  min_size            = 1
  max_size            = 1
  desired_capacity    = 1
  health_check_type   = "EC2"
  vpc_zone_identifier = [aws_default_subnet.az1.id, aws_default_subnet.az2.id]

  launch_template {
    id      = aws_launch_template.bastion.id
    version = aws_launch_template.bastion.latest_version
  }

  tag {
    key                 = "Name"
    value               = "bastion"
    propagate_at_launch = true
  }

  depends_on = [aws_iam_role_policy.associate_eip]
}

output "bastion_ip" {
  description = "Elastic IP of the bastion"
  value       = aws_eip.bastion.public_ip
}

output "ssh_command" {
  description = "Command to connect to the bastion"
  value       = "ssh ec2-user@${aws_eip.bastion.public_ip}"
}
