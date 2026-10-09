locals {
  nodectl_server_name = "nodectl.${var.stack_id}.${var.openbao_internal_zone}"
}

resource "tls_private_key" "nodectl_server_ca" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_self_signed_cert" "nodectl_server_ca" {
  private_key_pem   = tls_private_key.nodectl_server_ca.private_key_pem
  is_ca_certificate = true

  subject {
    common_name = "keepsmith-nodectl-server-ca-${var.stack_id}"
  }

  validity_period_hours = 87600 # 10 years

  allowed_uses = [
    "cert_signing",
    "crl_signing",
  ]
}

resource "tls_private_key" "nodectl_server" {
  algorithm   = "ECDSA"
  ecdsa_curve = "P256"
}

resource "tls_cert_request" "nodectl_server" {
  private_key_pem = tls_private_key.nodectl_server.private_key_pem
  dns_names       = [local.nodectl_server_name]

  subject {
    common_name  = local.nodectl_server_name
    organization = var.stack_id
  }
}

resource "tls_locally_signed_cert" "nodectl_server" {
  cert_request_pem   = tls_cert_request.nodectl_server.cert_request_pem
  ca_private_key_pem = tls_private_key.nodectl_server_ca.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.nodectl_server_ca.cert_pem

  validity_period_hours = 19800 # 825 days

  allowed_uses = [
    "digital_signature",
    "server_auth",
  ]
}

resource "aws_ssm_parameter" "nodectl_server_tls" {
  name        = "/keepsmith/stacks/${var.stack_id}/nodectl/server-identity"
  description = "TLS server certificate, private key, and signing CA for Keepsmith nodectl"
  type        = "SecureString"
  tier        = "Standard"
  key_id      = "alias/aws/ssm"
  value = jsonencode({
    cert_pem    = tls_locally_signed_cert.nodectl_server.cert_pem
    key_pem     = tls_private_key.nodectl_server.private_key_pem
    ca_cert_pem = tls_self_signed_cert.nodectl_server_ca.cert_pem
  })

  lifecycle {
    precondition {
      condition = length(jsonencode({
        cert_pem    = tls_locally_signed_cert.nodectl_server.cert_pem
        key_pem     = tls_private_key.nodectl_server.private_key_pem
        ca_cert_pem = tls_self_signed_cert.nodectl_server_ca.cert_pem
      })) <= 4096
      error_message = "The nodectl TLS identity exceeds the 4 KB SSM Standard parameter limit."
    }
  }
}
