# SPDX-License-Identifier: MPL-2.0

output "openbao_dns_name" {
  description = "Internal DNS name of the OpenBao cluster"
  value       = local.openbao_internal_fqdn
}

output "mtls_ca_cert_pem" {
  description = "mTLS client CA public certificate for registering with the control plane"
  value       = module.agent.mtls_ca_cert_pem
  sensitive   = true
}

output "openbao_load_balancer_arn" {
  description = "ARN of the load balancer"
  value       = aws_lb.openbao.arn
}

output "openbao_load_balancer_target_group_arn" {
  description = "ARN of the load balancer target group"
  value       = aws_lb_target_group.openbao.arn
}
