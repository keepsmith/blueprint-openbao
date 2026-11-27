# SPDX-License-Identifier: MPL-2.0

# Development extras are only used by development builds.
variable "api_ca_cert_pem" {
  type        = string
  description = "CA certificate PEM for verifying the control plane's server certificate"
  default     = ""
}

variable "development_install_tailscale" {
  type        = bool
  description = "Install Tailscale on the agent node for remote access"
  default     = false
}

variable "development_tailscale_auth_key" {
  type        = string
  description = "Tailscale auth key for unattended installation"
  default     = ""
  sensitive   = true
}
