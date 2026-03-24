output "bastion_ui_url" {
  description = "Public UI URL of bastion host (when insecure_deploy_bastion is enabled)"
  value       = var.insecure_deploy_bastion ? "https://${aws_instance.bastion[0].public_dns}:8200/ui/" : null
}

output "bastion_public_ip" {
  description = "Public IP of bastion host (when insecure_deploy_bastion is enabled)"
  value       = var.insecure_deploy_bastion ? aws_instance.bastion[0].public_ip : null
}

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
