module "agent" {
  source = "../modules/agent-aws-ec2"

  // The agent requires a network connection and internal DNS.
  depends_on = [
    aws_route.private_default,
    aws_route53_record.internal_soa,
    aws_route53_record.openbao,
  ]

  stack_id          = var.stack_id
  subnet_ids        = split(",", data.aws_cloudformation_stack.openbao.outputs["PrivateSubnetIds"])
  security_group_id = data.aws_cloudformation_stack.openbao.outputs["AgentSecurityGroupId"]
  ami_id            = var.agent_ami_id
  instance_type     = var.agent_instance_type

  agent_url              = var.agent_url
  signing_public_key_b64 = var.signing_public_key_b64
  agent_api_endpoint     = var.agent_api_endpoint
  api_ca_cert_pem        = var.api_ca_cert_pem

  development_install_tailscale  = var.development_install_tailscale
  development_tailscale_auth_key = var.development_tailscale_auth_key

  instance_profile_arn = data.aws_cloudformation_stack.openbao.outputs["AgentInstanceProfileArn"]

  // The OpenBao CA cert does not exist until keepsmith-bootstrap runs, so cannot
  // be reliably accessed with a Tofu data source.
  stack_env = {
    KEEPSMITH_OPENBAO_CLUSTER_URL              = "https://${local.openbao_internal_fqdn}:8200"
    KEEPSMITH_OPENBAO_CACERT                   = "/etc/keepsmith/openbao-ca.crt"
    KEEPSMITH_OPENBAO_NODECTL_PORT             = data.aws_cloudformation_stack.openbao.parameters["OpenBaoNodectlPort"]
    KEEPSMITH_AWS_SNAPSHOTS_BUCKET_NAME        = data.aws_cloudformation_stack.openbao.outputs["SnapshotsBucketName"]
    KEEPSMITH_AWS_AUDIT_LOGS_BUCKET_NAME       = data.aws_cloudformation_stack.openbao.outputs["AuditLogsBucketName"]
    KEEPSMITH_AWS_ROOT_CREDENTIALS_SECRET_NAME = data.aws_cloudformation_stack.openbao.parameters["OpenBaoRootCredentialsSecretName"]
  }
}
