# Self-healing bastion host on AWS, in Terraform

![Architecture](bastion_host_asg.jpg)

A single SSH entry point that replaces itself and keeps the same address. An Auto Scaling group keeps one instance running across two Availability Zones. If the instance stops or is terminated, the group launches a new one, which claims the same Elastic IP at boot.

## How it works

1. Terraform reserves an Elastic IP and passes its ID to the launch template.
2. The Auto Scaling group keeps exactly one instance running.
3. At first boot, `auto-assign-elastic-ip.sh` moves the Elastic IP to the new instance. An IAM role allows only that action.
4. The security group accepts SSH from one address range only.

## Usage

You need Terraform 1.5 or later, an SSH key pair, a default VPC in the region, and AWS credentials in your environment, for example from `aws configure` or `aws sso login`.

```sh
git clone https://github.com/idyakov/bastion_host_asg
cd bastion_host_asg
terraform init
terraform plan
terraform apply
```

The `ssh_command` output shows how to connect. By default, SSH is open only to the public IP of the machine that runs Terraform. To set it yourself:

```sh
terraform apply \
  -var 'ssh_cidr=203.0.113.10/32' \
  -var 'public_key_path=~/.ssh/my-key.pub'
```

To see the recovery, terminate the instance in the EC2 console and wait for the group to launch a new one. Then connect to the same address again. SSH will warn that the host key has changed, because it is a new instance.

These resources cost money while they run. Remove them with:

```sh
terraform destroy
```

## Changes in December 2026

This update:

- removed leftover merge conflict markers that stopped the project from running
- replaced the launch configuration, which newer AWS accounts cannot create, with a launch template
- moved from Amazon Linux 2, now at end of life, to Amazon Linux 2023
- required IMDSv2 and updated the boot script to use it
- took AWS keys out of the Terraform variables and reduced the IAM policy to one action
- removed the bundled Terraform binary and editor files, and added a validation workflow
