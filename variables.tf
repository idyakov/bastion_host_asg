variable "region" {
  type        = string
  description = "AWS region to deploy to"
  default     = "us-east-1"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type (x86_64)"
  default     = "t3.micro"
}

variable "public_key_path" {
  type        = string
  description = "Path to the SSH public key to install on the bastion"
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_cidr" {
  type        = string
  description = "CIDR allowed to connect over SSH, for example 203.0.113.10/32. Leave null to use the public IP of the machine running Terraform."
  default     = null
}

variable "role_name" {
  type        = string
  description = "Name of the IAM role for the bastion"
  default     = "bastion-role"
}

variable "project" {
  type        = string
  description = "Project tag"
  default     = "bastion"
}

variable "owner" {
  type        = string
  description = "Owner tag"
  default     = "idyakov"
}
