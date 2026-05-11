output "openbao_dns_name" {
  description = "Internal DNS name of the OpenBao cluster"
  value       = local.openbao_internal_fqdn
}

output "openbao_asg_name" {
  description = "Name of the OpenBao autoscaling group"
  value       = var.openbao_high_availability ? aws_autoscaling_group.openbao[0].name : ""
}

output "mtls_ca_cert_pem" {
  description = "mTLS client CA public certificate for registering with the control plane"
  value       = tls_self_signed_cert.mtls_ca.cert_pem
  sensitive   = true
}

output "openbao_load_balancer_arn" {
  description = "ARN of the load balancer, or null if no load balancer is present"
  value       = var.openbao_high_availability ? aws_lb.openbao[0].arn : null
}

output "openbao_load_balancer_target_group_arn" {
  description = "ARN of the load balancer target group, or null if no load balancer is present"
  value       = var.openbao_high_availability ? aws_lb_target_group.openbao[0].arn : null
}
