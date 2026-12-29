#!/usr/bin/env bash
# Runs at first boot: moves the Elastic IP to this instance.
# Rendered by Terraform, which fills in the region and the allocation ID.
set -euo pipefail

metadata=http://169.254.169.254/latest

# IMDSv2 requires a session token
token=$(curl -sf -X PUT "$metadata/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 300")
instance_id=$(curl -sf -H "X-aws-ec2-metadata-token: $token" "$metadata/meta-data/instance-id")

# --allow-reassociation takes the address over from a previous instance
aws ec2 associate-address \
  --region "${region}" \
  --instance-id "$instance_id" \
  --allocation-id "${allocation_id}" \
  --allow-reassociation
