variable "region" {
  type        = string
  description = "AWS region to deploy to"
  default     = "eu-west-1"
}

variable "stackforger_aws_account_id" {
  type        = string
  description = "Stackforger's AWS account ID"
}

variable "base_ami_name_filter" {
  type        = string
  description = "EC2 AMI name filter for base image"
  default     = "*"
}

variable "existing_vpc_id" {
  type        = string
  description = "ID of an existing VPC to deploy into. If empty, a new VPC will be created."
  default     = ""
}

variable "existing_subnet_ids" {
  type        = list(string)
  description = "List of existing private subnet IDs within existing_vpc_id. Required when existing_vpc_id is set."
  default     = []
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block for the new VPC. Only used when existing_vpc_id is empty."
  default     = "10.50.0.0/16"
}

variable "stack_id" {
  type        = string
  description = "The primary uuidv4 of the stack"
}

variable "stack_id_short" {
  type        = string
  description = "The short ID of the stack"
}

variable "openbao_high_availability" {
  type        = bool
  description = "Deploy a high-availability cluster fronted by a load-balancer"
  default     = false
}

variable "openbao_version_install" {
  type        = string
  description = "The version of OpenBao to install during the initial provisioning process"
  default     = "2.5.0-beta20251125"
}

variable "openbao_github_deb_path" {
  type        = string
  description = "The download path for the OpenBao .deb package, without https://github.com/openbao/openbao/releases/"
}

variable "openbao_instance_type" {
  type        = string
  description = "EC2 instance type for the OpenBao nodes"
  default     = "t2.micro"
}

variable "openbao_root_volume_size" {
  type        = number
  description = "Size in GB of the root EBS volume for OpenBao nodes"
  default     = 20
}

variable "openbao_log_volume_size" {
  type        = number
  description = "Size in GB of the EBS volume for OpenBao logs, mounted at /var/log/openbao"
  default     = 5
}

variable "openbao_data_volume_size" {
  type        = number
  description = "Size in GB of the EBS volume for OpenBao state, mounted at /opt/openbao"
  default     = 20
}

variable "openbao_delete_data_volumes_on_termination" {
  type        = bool
  description = "Whether to delete OpenBao data and log EBS volumes when the instance is terminated"
  default     = true
}

variable "openbao_asg_min_size" {
  description = "Auto-scaling group minimum size"
  default     = 3
}

variable "openbao_asg_max_size" {
  type        = number
  description = "Auto-scaling group maximum size"
  default     = 7
}

variable "openbao_asg_desired_capacity" {
  type        = number
  description = "Auto-scaling group desired capacity"
  default     = 5
}

variable "openbao_internal_zone" {
  type        = string
  description = "Private DNS zone for the OpenBao cluster"
  default     = "stackforger.internal"
}

variable "openbao_internal_hostname" {
  type        = string
  description = "Hostname for the OpenBao cluster within the internal zone"
  default     = "vault"
}

variable "openbao_log_level" {
  type        = string
  description = "Log level for OpenBao server process"
  default     = "info"
}

variable "assume_customer_role" {
  type        = bool
  description = "Whether to assume a customer role"
  default     = false
}

variable "customer_aws_account_id" {
  type        = string
  description = "AWS account ID for the customer role"
  default     = null
}

variable "customer_role" {
  type        = string
  description = "Role name for the Stackriser control plane to assume"
  default     = null
}

variable "customer_external_id" {
  type        = string
  description = "External ID (cloud account ID) for the customer role"
  default     = null
}

resource "terraform_data" "validate_customer_role_vars" {
  lifecycle {
    precondition {
      condition     = !var.assume_customer_role || (var.customer_aws_account_id != null && var.customer_role != null && var.customer_external_id != null)
      error_message = "customer_aws_account_id, customer_role, and customer_external_id are required when assume_customer_role is true"
    }
  }
}

resource "terraform_data" "validate_network_vars" {
  lifecycle {
    precondition {
      condition     = var.existing_vpc_id == "" || length(var.existing_subnet_ids) > 0
      error_message = "existing_subnet_ids must be provided when existing_vpc_id is set"
    }
  }
}

variable "agent_url" {
  type        = string
  description = "URL from which to download the agent"
  default     = "https://stackforger-downloads-development.s3.amazonaws.com/agent/stackforger-agent-linux-amd64-latest"
}

variable "bootstrap_url" {
  type        = string
  description = "URL from which to download the bootstrap binary"
  default     = "https://stackforger-downloads-development.s3.amazonaws.com/bootstrap/stackforger-bootstrap-linux-amd64-latest"
}

variable "signing_public_key_b64" {
  type        = string
  description = "Armored GPG public key used to verify Stackforger binary signatures"
}

variable "api_endpoint" {
  type        = string
  description = "API endpoint, e.g. agent-api.stackforger.com:443"
  default     = "localhost:9090"
}

variable "api_ca_cert_pem" {
  type        = string
  description = "CA certificate PEM for verifying the control plane's server certificate. Used only for development environments"
  default     = ""
}

variable "openbao_recovery_shares" {
  type        = number
  description = "Number of shares of the recovery key"
  default     = 1
}

variable "openbao_recovery_threshold" {
  type        = number
  description = "Number of key shares required for recovery operations"
  default     = 1
}

variable "openbao_root_credentials_secret_name" {
  type        = string
  description = "Name of the AWS SecretManager secret in which to store the root and recovery tokens"
}

variable "kms_seal_key_arn" {
  type        = string
  description = "ARN of the KMS auto-unseal key, created by the install-step CloudFormation stack"
}

variable "agent_state_bucket_name" {
  type        = string
  description = "S3 bucket name for agent state, must be account-regional namespace format"
}

variable "openbao_snapshots_bucket_name" {
  type        = string
  description = "S3 bucket name for storing OpenBao snapshots, must be account-regional namespace format"
}

variable "openbao_audit_logs_bucket_name" {
  type        = string
  description = "S3 bucket name for storing OpenBao audit logs, must be account-regional namespace format"
}

variable "openbao_raft_autopilot_min_quorum" {
  type        = number
  description = "OpenBao raft autopilot min quorum"
  default     = 3
}

variable "openbao_raft_autopilot_dead_server_last_contact_threshold" {
  type        = string
  description = "OpenBao raft autopilot dead server last contact threshold"
  default     = "10m"
}

# The following variables are only used in non-production builds of the Stackforger agent and bootstrap binaries.
# Production builds ignore these variables, even if they are set.

variable "insecure_install_tailscale" {
  type        = bool
  description = "Install Tailscale agent for remote access (insecure, dev only)"
  default     = false
}

variable "insecure_tailscale_auth_key" {
  type        = string
  description = "Tailscale auth key for unattended installation (insecure, dev only)"
  default     = ""
  sensitive   = true
}
