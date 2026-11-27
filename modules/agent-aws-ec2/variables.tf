# SPDX-License-Identifier: MPL-2.0

variable "stack_id" {
  type        = string
  description = "The stack ID"
}

variable "security_group_id" {
  type        = string
  description = "ID of the agent node's security group, created by the customer's CloudFormation stack"
}

variable "subnet_ids" {
  type        = list(string)
  description = "Subnet IDs the agent node's ASG may launch into. Must have a route to the internet or AWS APIs (e.g. via NAT Gateway); the agent node has no inbound requirements of its own"
}

variable "ami_id" {
  type        = string
  description = "AMI ID for the agent node (built from packer-templates' agent-aws template)"
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type for the agent node"
}

variable "min_size" {
  type    = number
  default = 1
}

variable "max_size" {
  type    = number
  default = 1
}

variable "desired_capacity" {
  type    = number
  default = 1
}

variable "agent_url" {
  type        = string
  description = "URL from which to download the agent binary"
}

variable "agent_notices_url" {
  type        = string
  description = "URL from which to download the agent notices"
}

variable "signing_public_key_b64" {
  type        = string
  description = "Base64-encoded armored GPG public key used to verify the agent binary"
}

variable "agent_api_endpoint" {
  type        = string
  description = "Agent API endpoint"
}

variable "instance_profile_arn" {
  type        = string
  description = "ARN of the agent node's instance profile, created by the customer's CloudFormation stack"
}

variable "stack_env" {
  type        = map(string)
  description = "Additional KEEPSMITH_* environment variables specific to the stack type this agent node serves"
  default     = {}
}

variable "stack_ca_certificates" {
  type        = map(string)
  description = "CA certificates to install on the agent node, mapping absolute destination paths to PEM contents"
  default     = {}
}

variable "tags" {
  type        = map(string)
  description = "Additional tags to apply to created resources"
  default     = {}
}
