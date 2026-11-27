# SPDX-License-Identifier: MPL-2.0

# Development extras are only used by development builds.
# See
# https://github.com/keepsmith/agent/tree/main/cmd/agent/development_extras.go.
variable "api_ca_cert_pem" {
  type        = string
  description = "CA certificate PEM for verifying the control plane's server certificate. Only used by development builds."
  default     = ""
}

variable "development_install_tailscale" {
  type        = bool
  description = "Install Tailscale on the agent node. Only used by development builds."
  default     = false
}

variable "development_tailscale_auth_key" {
  type        = string
  description = "Tailscale auth key for unattended installation. Only used by development builds."
  default     = ""
  sensitive   = true
}
