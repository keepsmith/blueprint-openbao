provider "aws" {
  region = var.region

  dynamic "assume_role" {
    for_each = var.assume_customer_role ? [1] : []

    content {
      role_arn     = var.customer_role
      external_id  = var.customer_external_id
      session_name = "stackforger-operation"
      duration     = "1h"
    }
  }
}

locals {
  stack_id_short        = substr(var.stack_id, 0, 8)
  openbao_internal_fqdn = "${var.openbao_internal_hostname}.${var.openbao_internal_zone}"
}

resource "terraform_data" "ha_lock" {
  input = var.openbao_high_availability

  lifecycle {
    ignore_changes = [input]

    postcondition {
      condition     = self.output == var.openbao_high_availability
      error_message = "Changing openbao_high_availability after initial deployment is not supported"
    }
  }
}

data "aws_ami" "openbao" {
  most_recent = true

  filter {
    name   = "name"
    values = ["stackforger-alpha-*"]
  }

  owners = ["500234531319"] # stackforger-commons
}

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "this" {
  cidr_block                       = "10.50.0.0/16"
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

resource "aws_eip" "nat" {
  domain = "vpc"
}

// TODO: high-availability
resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = values(aws_subnet.public)[0].id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id

  # IPv4 via NAT
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this.id
  }

  # IPv6 via egress-only IGW
  route {
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.this.id
  }
}

resource "aws_subnet" "private" {
  for_each = toset(data.aws_availability_zones.available.names)

  vpc_id                          = aws_vpc.this.id
  availability_zone               = each.key
  assign_ipv6_address_on_creation = true
  cidr_block                      = cidrsubnet(aws_vpc.this.cidr_block, 5, index(data.aws_availability_zones.available.names, each.key)) # newbits = 5, 2048 IPs per subnet
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.this.ipv6_cidr_block, 8, index(data.aws_availability_zones.available.names, each.key))
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  route {
    ipv6_cidr_block = "::/0"
    gateway_id      = aws_internet_gateway.this.id
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_subnet" "public" {
  for_each = toset(data.aws_availability_zones.available.names)

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = cidrsubnet(aws_vpc.this.cidr_block, 5, index(data.aws_availability_zones.available.names, each.key) + 10)
  ipv6_cidr_block   = cidrsubnet(aws_vpc.this.ipv6_cidr_block, 8, index(data.aws_availability_zones.available.names, each.key) + 10)
}

resource "aws_security_group" "openbao" {
  name   = "openbao-${local.stack_id_short}"
  vpc_id = aws_vpc.this.id

  # OpenBao listener (TODO: tighten)
  ingress {
    description = "OpenBao listener"
    from_port   = 8200
    to_port     = 8200
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "OpenBao cluster listener"
    from_port   = 8201
    to_port     = 8201
    protocol    = "tcp"
    self        = true
  }

  # Outbound (TODO: review)
  egress {
    from_port        = 0
    to_port          = 0
    protocol         = "-1"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }
}

resource "aws_iam_role" "openbao" {
  name = "openbao-instance-role-${local.stack_id_short}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = ["ec2.amazonaws.com", "scheduler.amazonaws.com"]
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
      },
      {
        Sid    = "KMSAutoUnseal"
        Effect = "Allow"
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:DescribeKey",
        ]
        Resource = aws_kms_key.openbao_seal.arn
      },
      {
        Sid      = "S3StateBucket"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.state_bucket_name}"
      },
      {
        Sid      = "S3StateBucketObjects"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject"]
        Resource = "arn:aws:s3:::${var.state_bucket_name}/*"
      },
      {
        Sid      = "S3SnapshotBucketObjects"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:GetObject"],
        Resource = "arn:aws:s3:::${var.snapshots_bucket_name}/*"
      },
      {
        Sid    = "InitSecretsManager"
        Effect = "Allow"
        Action = [
          "secretsmanager:CreateSecret",
          "secretsmanager:PutSecretValue",
          "secretsmanager:DescribeSecret",
        ]
        Resource = "arn:aws:secretsmanager:${var.region}:*:secret:openbao-root-credentials-${local.stack_id_short}*"
      },
      {
        Sid      = "AWSAuthSetup"
        Effect   = "Allow"
        Action   = ["iam:GetRole"]
        Resource = aws_iam_role.openbao.arn
      },
      {
        Sid      = "SQS"
        Effect   = "Allow"
        Action   = ["sqs:SendMessage", "sqs:GetQueueAttributes", "sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:ChangeMessageVisibility"]
        Resource = aws_sqs_queue.actions.arn
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  count      = var.insecure_enable_ssm ? 1 : 0
  role       = aws_iam_role.openbao.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "openbao" {
  name = "openbao-instance-profile-${local.stack_id_short}"
  role = aws_iam_role.openbao.name
}

resource "aws_launch_template" "openbao" {
  image_id               = data.aws_ami.openbao.id
  instance_type          = var.openbao_instance_type
  vpc_security_group_ids = [aws_security_group.openbao.id]
  description            = "openbao-node"
  update_default_version = true

  user_data = base64encode(templatefile(
    "${path.module}/templates/openbao-user-data.sh",
    {
      actions_queue_url            = aws_sqs_queue.actions.url
      agent_url                    = var.agent_url
      api_ca_cert_pem              = var.api_ca_cert_pem
      api_endpoint                 = var.api_endpoint
      api_insecure_tls_none        = var.api_insecure_tls_none
      api_insecure_tls_skip_verify = var.api_insecure_tls_skip_verify
      bootstrap_url                = var.bootstrap_url
      mtls_client_cert_pem         = tls_locally_signed_cert.mtls_client.cert_pem
      mtls_client_key_pem          = tls_private_key.mtls_client.private_key_pem
      insecure_install_tailscale   = var.insecure_install_tailscale
      kms_seal_key_arn             = aws_kms_key.openbao_seal.arn
      openbao_ca_cert_pem          = tls_self_signed_cert.openbao_ca.cert_pem
      openbao_ca_private_key_pem   = tls_self_signed_cert.openbao_ca.private_key_pem
      openbao_dns_name             = local.openbao_internal_fqdn
      openbao_instance_role_arn    = aws_iam_role.openbao.arn
      openbao_github_deb_path      = var.openbao_github_deb_path
      openbao_recovery_shares      = var.openbao_recovery_shares
      openbao_recovery_threshold   = var.openbao_recovery_threshold
      openbao_version_install      = var.openbao_version_install
      region                       = var.region
      snapshots_bucket_name        = var.snapshots_bucket_name
      stack_id                     = var.stack_id
      stack_id_short               = local.stack_id_short
      state_bucket_name            = var.state_bucket_name
      tailscale_auth_key           = var.insecure_tailscale_auth_key
    },
  ))

  metadata_options {
    http_tokens = "required"
  }

  iam_instance_profile {
    name = aws_iam_instance_profile.openbao.name
  }

  tag_specifications {
    resource_type = "instance"

    tags = {
      Name         = "openbao-node"
      openbao-role = "node"
    }
  }
}

# We don't use ELB health checks intentionally, to ensure that in normal
# operation all requests are routed to the cluster leader. It may be possible to
# change this after OpenBao redirect-to-leader implementation has stabilized.
resource "aws_autoscaling_group" "openbao" {
  count            = var.openbao_high_availability ? 1 : 0
  min_size         = var.openbao_asg_min_size
  max_size         = var.openbao_asg_max_size
  desired_capacity = var.openbao_asg_desired_capacity

  vpc_zone_identifier = values(aws_subnet.private)[*].id

  launch_template {
    id      = aws_launch_template.openbao.id
    version = tostring(aws_launch_template.openbao.latest_version)
  }

  instance_refresh {
    strategy = "Rolling"

    preferences {
      min_healthy_percentage = 67
      instance_warmup        = 120
    }
  }
}

resource "aws_instance" "openbao" {
  count     = var.openbao_high_availability ? 0 : 1
  subnet_id = values(aws_subnet.private)[0].id

  launch_template {
    id      = aws_launch_template.openbao.id
    version = tostring(aws_launch_template.openbao.latest_version)
  }
}

resource "aws_lb" "openbao" {
  count              = var.openbao_high_availability ? 1 : 0
  name               = "openbao-nlb-${local.stack_id_short}"
  load_balancer_type = "network"
  internal           = true

  subnets = values(aws_subnet.private)[*].id
}

resource "aws_lb_target_group" "openbao" {
  count       = var.openbao_high_availability ? 1 : 0
  name        = "openbao-tg-${local.stack_id_short}"
  port        = 8200
  protocol    = "TCP"
  vpc_id      = aws_vpc.this.id
  target_type = "instance"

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

# Internal DNS

resource "aws_route53_zone" "internal" {
  name = var.openbao_internal_zone

  vpc {
    vpc_id = aws_vpc.this.id
  }
}

resource "aws_route53_record" "openbao_ha" {
  count   = var.openbao_high_availability ? 1 : 0
  zone_id = aws_route53_zone.internal.zone_id
  name    = local.openbao_internal_fqdn
  type    = "A"

  alias {
    name                   = aws_lb.openbao[0].dns_name
    zone_id                = aws_lb.openbao[0].zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "openbao" {
  count   = var.openbao_high_availability ? 0 : 1
  zone_id = aws_route53_zone.internal.zone_id
  name    = local.openbao_internal_fqdn
  type    = "A"
  ttl     = 300
  records = [aws_instance.openbao[0].private_ip]
}

# Bastion host to proxy traffic to internal NLB (insecure, dev only)
resource "aws_security_group" "bastion" {
  count  = var.insecure_deploy_bastion ? 1 : 0
  name   = "openbao-bastion-${local.stack_id_short}"
  vpc_id = aws_vpc.this.id

  # OpenBao port from anywhere (insecure, dev only)
  ingress {
    description = "OpenBao proxy from anywhere"
    from_port   = 8200
    to_port     = 8200
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Outbound to anywhere
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_iam_role" "bastion" {
  count = var.insecure_deploy_bastion ? 1 : 0
  name  = "openbao-bastion-role-${local.stack_id_short}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "bastion_ssm" {
  count      = var.insecure_deploy_bastion ? 1 : 0
  role       = aws_iam_role.bastion[0].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "bastion" {
  count = var.insecure_deploy_bastion ? 1 : 0
  name  = "openbao-bastion-profile-${local.stack_id_short}"
  role  = aws_iam_role.bastion[0].name
}

data "aws_ami" "debian" {
  most_recent = true

  filter {
    name   = "name"
    values = ["debian-13-amd64-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }

  owners = ["136693071363"] # Debian official
}

resource "aws_instance" "bastion" {
  count                       = var.insecure_deploy_bastion ? 1 : 0
  ami                         = data.aws_ami.debian.id
  instance_type               = "t2.micro"
  subnet_id                   = values(aws_subnet.public)[0].id
  vpc_security_group_ids      = [aws_security_group.bastion[0].id]
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.bastion[0].name

  user_data_base64 = base64encode(templatefile(
    "${path.module}/templates/cloud-init-bastion.yml.tftpl",
    {
      openbao_dns_name = local.openbao_internal_fqdn
    },
  ))

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "openbao-bastion"
  }
}

resource "tls_private_key" "openbao_ca" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_self_signed_cert" "openbao_ca" {
  private_key_pem   = tls_private_key.openbao_ca.private_key_pem
  is_ca_certificate = true

  subject {
    common_name = "openbao-cluster-ca"
  }

  validity_period_hours = 87600 # 10 years

  allowed_uses = [
    "cert_signing",
    "crl_signing",
  ]
}

resource "tls_private_key" "mtls_ca" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_self_signed_cert" "mtls_ca" {
  private_key_pem   = tls_private_key.mtls_ca.private_key_pem
  is_ca_certificate = true

  subject {
    common_name = "stackforger-mtls-ca"
  }

  validity_period_hours = 87600 # 10 years

  allowed_uses = [
    "cert_signing",
    "crl_signing",
  ]
}

resource "tls_private_key" "mtls_client" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_cert_request" "mtls_client" {
  private_key_pem = tls_private_key.mtls_client.private_key_pem

  subject {
    common_name  = "stackforger-agent"
    organization = var.stack_id
  }
}

resource "tls_locally_signed_cert" "mtls_client" {
  cert_request_pem   = tls_cert_request.mtls_client.cert_request_pem
  ca_private_key_pem = tls_private_key.mtls_ca.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.mtls_ca.cert_pem

  validity_period_hours = 8760 # 1 year

  allowed_uses = [
    "client_auth",
    "digital_signature",
  ]
}

resource "aws_kms_key" "openbao_seal" {
  description             = "OpenBao auto-unseal key"
  deletion_window_in_days = 30

  tags = {
    Name = "openbao-auto-unseal-key"
  }
}

# Queue

resource "aws_sqs_queue" "actions" {
  name                        = "openbao-actions-${local.stack_id_short}.fifo"
  fifo_queue                  = true
  content_based_deduplication = true
  receive_wait_time_seconds   = 10
  visibility_timeout_seconds  = var.actions_queue_processing_timeout_seconds
  message_retention_seconds   = 86400

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.actions_dlq.arn
    maxReceiveCount     = 1 # No retries - move to DLQ on first failure
  })
}

resource "aws_sqs_queue" "actions_dlq" {
  name                        = "openbao-actions-${local.stack_id_short}-dlq.fifo"
  fifo_queue                  = true
  content_based_deduplication = true
  receive_wait_time_seconds   = 10
  visibility_timeout_seconds  = var.actions_queue_processing_timeout_seconds
  message_retention_seconds   = 604800 # 1 week
}

resource "aws_scheduler_schedule_group" "openbao" {
  name = "openbao-${local.stack_id_short}"
}

resource "aws_scheduler_schedule" "snapshots" {
  name       = "openbao-snapshots-schedule"
  group_name = aws_scheduler_schedule_group.openbao.name

  flexible_time_window {
    mode = "OFF"
  }

  // TODO: define a real schedule
  // TODO: link to PeriodicIntervalSeconds config in grpc.go
  schedule_expression = "cron(*/5 * * * ? *)"

  target {
    arn      = aws_sqs_queue.actions.arn
    role_arn = aws_iam_role.openbao.arn
    input    = jsonencode({ scheduled = true })
    sqs_parameters {
      message_group_id = "snapshots-create"
    }
  }
}

# Snapshots

resource "aws_s3_bucket" "snapshots" {
  bucket        = var.snapshots_bucket_name
  force_destroy = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "snapshots" {
  bucket = aws_s3_bucket.snapshots.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
