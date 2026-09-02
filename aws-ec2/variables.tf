variable "region" {
  type        = string
  description = "AWS region to deploy to"
  default     = "eu-west-1"
}

variable "stack_id" {
  type        = string
  description = "The stack ID"
}

variable "openbao_internal_zone" {
  type        = string
  description = "Private DNS zone for the OpenBao cluster"
  default     = "keepsmith.internal"
}

variable "openbao_internal_hostname" {
  type        = string
  description = "Hostname for the OpenBao cluster within the internal zone"
  default     = "vault"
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
  description = "ARN of the customer role for the Keepsmith control plane to assume"
  default     = null
}

variable "customer_external_id" {
  type        = string
  description = "External ID (stack ID) for the customer role"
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

# Agent configuration

variable "agent_ami_id" {
  type        = string
  description = "AMI ID for the agent node (built from packer-templates' agent-aws template)"
}

variable "agent_instance_type" {
  type        = string
  description = "EC2 instance type for the agent node"
  default     = "t3.micro"
}

variable "agent_url" {
  type        = string
  description = "URL from which to download the agent binary"
  default     = "https://keepsmith-downloads-development.s3.amazonaws.com/releases/agent/keepsmith-agent-linux-amd64-latest"
}

variable "signing_public_key_b64" {
  type        = string
  description = "Base64-encoded armored GPG public key used to verify the agent binary"
}

variable "agent_api_endpoint" {
  type        = string
  description = "Agent API endpoint"
  default     = "agent-api.keepsmith.io:443"
}
