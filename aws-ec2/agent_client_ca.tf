# SPDX-License-Identifier: MPL-2.0

# OpenBao nodectl and node_exporter use this public CA certificate to authenticate the
# existing per-stack Keepsmith agent client identity. The corresponding CA
# private key remains only in OpenTofu state.
resource "aws_ssm_parameter" "agent_client_ca" {
  name        = "/keepsmith/stacks/${var.stack_id}/agent/client-ca"
  description = "Public CA certificate used to authenticate the Keepsmith agent"
  type        = "String"
  tier        = "Standard"
  value       = module.agent.mtls_ca_cert_pem

  lifecycle {
    precondition {
      condition     = length(module.agent.mtls_ca_cert_pem) <= 4096
      error_message = "The agent client CA exceeds the 4 KB SSM Standard parameter limit."
    }
  }
}
