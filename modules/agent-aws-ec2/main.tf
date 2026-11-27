# SPDX-License-Identifier: MPL-2.0

# The agent node's instance role, profile, permissions boundary and security
# group are defined in the customer's CloudFormation stack, not here: it runs
# Keepsmith-controlled code, so keeping the control plane unable to create or
# modify them is what lets the customer bound what Keepsmith can do. This module
# only passes the profile (var.instance_profile_arn) and security group
# (var.security_group_id) to the launch template below.

locals {
  user_data = templatefile("${path.module}/userdata.sh.tftpl", {
    agent_url                      = var.agent_url
    signing_public_key_b64         = var.signing_public_key_b64
    agent_api_endpoint             = var.agent_api_endpoint
    api_ca_cert_pem                = var.api_ca_cert_pem
    mtls_client_cert_pem           = tls_locally_signed_cert.mtls_client.cert_pem
    stack_id                       = var.stack_id
    mtls_client_key_secret_arn     = aws_secretsmanager_secret.mtls_client_key.arn
    development_install_tailscale  = var.development_install_tailscale
    development_tailscale_auth_key = var.development_tailscale_auth_key
    stack_env                      = var.stack_env
    stack_ca_certificates          = var.stack_ca_certificates
  })
}

resource "aws_launch_template" "agent" {
  name_prefix   = "keepsmith-agent-${var.stack_id}-"
  image_id      = var.ami_id
  instance_type = var.instance_type

  iam_instance_profile {
    arn = var.instance_profile_arn
  }

  vpc_security_group_ids = [var.security_group_id]

  metadata_options {
    http_tokens   = "required"
    http_endpoint = "enabled"
  }

  user_data = base64encode(local.user_data)

  tag_specifications {
    resource_type = "instance"
    tags = merge(var.tags, {
      Name              = "keepsmith-agent-${var.stack_id}"
      ManagedBy         = "keepsmith"
      "keepsmith:stack" = var.stack_id
      "keepsmith:role"  = "agent"
    })
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_autoscaling_group" "agent" {
  name                = "keepsmith-agent-${var.stack_id}"
  vpc_zone_identifier = var.subnet_ids
  min_size            = var.min_size
  max_size            = var.max_size
  desired_capacity    = var.desired_capacity
  health_check_type   = "EC2"

  launch_template {
    id      = aws_launch_template.agent.id
    version = aws_launch_template.agent.latest_version
  }

  # aws_autoscaling_group has no `tags` argument, so provider default_tags
  # never applies to it (unlike every other resource in this module) -
  # without these, the ASG is created with no tags at all, and the customer
  # CF template's IAM policy requires aws:RequestTag/ManagedBy and
  # aws:RequestTag/keepsmith:stack on autoscaling:CreateAutoScalingGroup.
  # propagate_at_launch is false: instance tagging is already handled by the
  # launch template's own tag_specifications.
  tag {
    key                 = "ManagedBy"
    value               = "keepsmith"
    propagate_at_launch = false
  }

  tag {
    key                 = "keepsmith:stack"
    value               = var.stack_id
    propagate_at_launch = false
  }
}
