data "aws_ami" "openbao" {
  most_recent = true

  filter {
    name   = "name"
    values = [var.base_ami_name_filter]
  }

  owners = [var.control_plane_aws_account_id]
}

data "aws_default_tags" "current" {}

resource "aws_iam_role" "openbao" {
  name = "keepsmith-openbao-instance-role-${var.stack_id}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = ["ec2.amazonaws.com"]
      }
    }]
  })
}

resource "aws_iam_role_policy" "openbao" {
  role = aws_iam_role.openbao.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "RaftAutoJoin"
        Effect   = "Allow"
        Action   = ["ec2:DescribeInstances"]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = var.region
          }
        }
      },
      {
        Sid    = "KMSAutoUnseal"
        Effect = "Allow"
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:DescribeKey",
        ]
        Resource = var.kms_seal_key_arn
      },
      {
        Sid      = "S3StateBucket"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.agent_state_bucket_name}"
      },
      {
        Sid      = "S3StateBucketObjects"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
        Resource = "arn:aws:s3:::${var.agent_state_bucket_name}/*"
      },
      {
        Sid      = "S3SnapshotBucketObjects"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"],
        Resource = "arn:aws:s3:::${var.openbao_snapshots_bucket_name}/*"
      },
      {
        Sid      = "S3AuditLogsBucket"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.openbao_audit_logs_bucket_name}"
        Condition = {
          StringLike = {
            "s3:prefix" = ["audit-logs/*"]
          }
        }
      },
      {
        Sid      = "S3AuditLogsBucketObjects"
        Effect   = "Allow"
        Action   = ["s3:PutObject"]
        Resource = "arn:aws:s3:::${var.openbao_audit_logs_bucket_name}/*"
      },
      {
        Sid    = "ManageRootCredentialsSecret"
        Effect = "Allow"
        Action = [
          "secretsmanager:CreateSecret",
          "secretsmanager:DescribeSecret",
          "secretsmanager:PutSecretValue",
          "secretsmanager:UpdateSecretVersionStage",
        ]
        Resource = "arn:aws:secretsmanager:${var.region}:*:secret:${var.openbao_root_credentials_secret_name}*"
      },
      {
        Sid      = "ReadRuntimeSecrets"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [aws_secretsmanager_secret.mtls_client_key.arn]
      },
      {
        Sid    = "ManageOpenBaoCASecret"
        Effect = "Allow"
        Action = [
          "secretsmanager:CreateSecret",
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue",
          "secretsmanager:RestoreSecret",
        ]
        Resource = "arn:aws:secretsmanager:${var.region}:*:secret:keepsmith-openbao-ca-${var.stack_id}*"
      },
      {
        Sid      = "AWSAuthSetup"
        Effect   = "Allow"
        Action   = ["iam:GetRole"]
        Resource = aws_iam_role.openbao.arn
      },
    ]
  })
}

resource "aws_iam_instance_profile" "openbao" {
  name = "keepsmith-openbao-instance-profile-${var.stack_id}"
  role = aws_iam_role.openbao.name
}

resource "aws_launch_template" "openbao" {
  image_id               = data.aws_ami.openbao.id
  instance_type          = var.openbao_instance_type
  vpc_security_group_ids = [aws_security_group.openbao.id]
  description            = "openbao-node"
  update_default_version = true

  user_data = base64encode(templatefile(
    "${path.module}/templates/openbao-user-data.tftpl",
    {
      agent_state_bucket_name                                   = var.agent_state_bucket_name
      agent_url                                                 = var.agent_url
      api_ca_cert_pem                                           = var.api_ca_cert_pem
      api_endpoint                                              = var.api_endpoint
      audit_logs_bucket_name                                    = var.openbao_audit_logs_bucket_name
      bootstrap_url                                             = var.bootstrap_url
      insecure_install_tailscale                                = var.insecure_install_tailscale
      kms_seal_key_arn                                          = var.kms_seal_key_arn
      mtls_client_cert_pem                                      = tls_locally_signed_cert.mtls_client.cert_pem
      mtls_client_key_secret_arn                                = aws_secretsmanager_secret.mtls_client_key.arn
      openbao_ca_secret_name                                    = "keepsmith-openbao-ca-${var.stack_id}"
      openbao_dns_name                                          = local.openbao_internal_fqdn
      openbao_github_deb_path                                   = var.openbao_github_deb_path
      openbao_instance_role_arn                                 = aws_iam_role.openbao.arn
      openbao_log_level                                         = var.openbao_log_level
      openbao_raft_autopilot_dead_server_last_contact_threshold = var.openbao_raft_autopilot_dead_server_last_contact_threshold
      openbao_raft_autopilot_min_quorum                         = var.openbao_raft_autopilot_min_quorum
      openbao_recovery_shares                                   = var.openbao_recovery_shares
      openbao_recovery_threshold                                = var.openbao_recovery_threshold
      openbao_root_credentials_secret_name                      = var.openbao_root_credentials_secret_name
      openbao_version_install                                   = var.openbao_version_install
      signing_public_key_b64                                    = var.signing_public_key_b64
      snapshots_bucket_name                                     = var.openbao_snapshots_bucket_name
      stack_id                                                  = var.stack_id
      tailscale_auth_key                                        = var.insecure_tailscale_auth_key
    },
  ))

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_type           = "gp3"
      volume_size           = var.openbao_root_volume_size
      encrypted             = true
      delete_on_termination = true
    }
  }

  block_device_mappings {
    device_name = "/dev/xvdf"

    ebs {
      volume_type           = "gp3"
      volume_size           = var.openbao_log_volume_size
      encrypted             = true
      delete_on_termination = var.openbao_delete_data_volumes_on_termination
    }
  }

  block_device_mappings {
    device_name = "/dev/xvdg"

    ebs {
      volume_type           = "gp3"
      volume_size           = var.openbao_data_volume_size
      encrypted             = true
      delete_on_termination = var.openbao_delete_data_volumes_on_termination
    }
  }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  iam_instance_profile {
    name = aws_iam_instance_profile.openbao.name
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name                         = "openbao-node"
      "keepsmith:openbao-role"     = "node"
      "keepsmith:openbao-autojoin" = var.stack_id
    }
  }
}

# We don't use ELB health checks intentionally, to ensure that in normal
# operation all requests are routed to the cluster leader. It may be possible to
# change this after OpenBao redirect-to-leader implementation has stabilized.
resource "aws_autoscaling_group" "openbao" {
  name             = "openbao-asg-${var.stack_id}"
  count            = var.openbao_high_availability ? 1 : 0
  min_size         = var.openbao_asg_min_size
  max_size         = var.openbao_asg_max_size
  desired_capacity = var.openbao_asg_desired_capacity
  suspended_processes = [
    "AZRebalance",
    "AlarmNotification",
    "InstanceRefresh",
    "ScheduledActions",
  ]

  vpc_zone_identifier = local.private_subnet_ids

  launch_template {
    id      = aws_launch_template.openbao.id
    version = tostring(aws_launch_template.openbao.latest_version)
  }

  dynamic "tag" {
    for_each = data.aws_default_tags.current.tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }
}

resource "aws_instance" "openbao" {
  count     = var.openbao_high_availability ? 0 : 1
  subnet_id = local.private_subnet_ids[0]

  launch_template {
    id      = aws_launch_template.openbao.id
    version = tostring(aws_launch_template.openbao.latest_version)
  }
}

resource "aws_lb" "openbao" {
  count              = var.openbao_high_availability ? 1 : 0
  name               = "openbao-nlb-${var.stack_id}"
  load_balancer_type = "network"
  internal           = true

  subnets = local.private_subnet_ids
}

resource "aws_lb_target_group" "openbao" {
  count                  = var.openbao_high_availability ? 1 : 0
  name                   = "openbao-tg-${var.stack_id}"
  port                   = 8200
  protocol               = "TCP"
  vpc_id                 = local.vpc_id
  target_type            = "instance"
  deregistration_delay   = 30
  connection_termination = true

  health_check {
    protocol = "HTTPS"
    port     = "8200"
    path     = "/v1/sys/health"
    # Allow 501 responses, which are required to route traffic correctly during
    # cluster initialization. Do not allow standby nodes to receive requests
    # directly until OpenBao redirect-to-leader implementation (introduced in
    # 2.5?) has stabilized.
    matcher = "200,501"
  }
}

resource "aws_lb_listener" "openbao" {
  count             = var.openbao_high_availability ? 1 : 0
  load_balancer_arn = aws_lb.openbao[0].arn
  port              = 8200
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.openbao[0].arn
  }
}

resource "aws_autoscaling_attachment" "openbao" {
  count                  = var.openbao_high_availability ? 1 : 0
  autoscaling_group_name = aws_autoscaling_group.openbao[0].name
  lb_target_group_arn    = aws_lb_target_group.openbao[0].arn
}
