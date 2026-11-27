# SPDX-License-Identifier: MPL-2.0

output "mtls_ca_cert_pem" {
  description = "mTLS client CA public certificate for registering with the control plane"
  value       = tls_self_signed_cert.mtls_ca.cert_pem
  sensitive   = true
}
