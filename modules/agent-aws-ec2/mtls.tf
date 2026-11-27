# SPDX-License-Identifier: MPL-2.0

# This mTLS CA and client certificate authenticate the agent node to Keepsmith
# services. Owned by this module rather than the calling stack config, since
# it's identical for every agent node regardless of stack type.
resource "tls_private_key" "mtls_ca" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_self_signed_cert" "mtls_ca" {
  private_key_pem   = tls_private_key.mtls_ca.private_key_pem
  is_ca_certificate = true

  subject {
    common_name = "keepsmith-mtls-ca"
  }

  validity_period_hours = 87600 # 10 years

  allowed_uses = [
    "cert_signing",
    "crl_signing",
  ]
}

# Note: must bump aws_secretsmanager_secret_version.mtls_client_key if tainted/rotated:
resource "tls_private_key" "mtls_client" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tls_cert_request" "mtls_client" {
  private_key_pem = tls_private_key.mtls_client.private_key_pem

  subject {
    common_name  = "keepsmith-agent"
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

resource "aws_secretsmanager_secret" "mtls_client_key" {
  name                    = "keepsmith-mtls-client-key-${var.stack_id}"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "mtls_client_key" {
  secret_id                = aws_secretsmanager_secret.mtls_client_key.id
  secret_string_wo         = tls_private_key.mtls_client.private_key_pem
  secret_string_wo_version = 1 # Must be bumped if tls_private_key.mtls_client is changed.
}
