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
  value       = aws_route53_record.openbao.fqdn
}

output "aws_actions_queue_url" {
  description = "AWS SQS URL for the actions queue"
  value       = aws_sqs_queue.actions.url
}

output "mtls_ca_cert_pem" {
  description = "mTLS client CA public certificate for registering with the control plane"
  value       = tls_self_signed_cert.mtls_ca.cert_pem
}
