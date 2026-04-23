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
