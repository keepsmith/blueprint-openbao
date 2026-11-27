# SPDX-License-Identifier: MPL-2.0

module "agent" {
  source = "../modules/agent-aws-ec2"

  // The agent requires a network connection and internal DNS.
  depends_on = [
    aws_route.private_default,
    aws_route53_record.openbao,
  ]

  stack_id          = var.stack_id
  subnet_ids        = split(",", data.aws_cloudformation_stack.openbao.outputs["PrivateSubnetIds"])
  security_group_id = data.aws_cloudformation_stack.openbao.outputs["AgentSecurityGroupId"]
  ami_id            = var.agent_ami_id
  instance_type     = var.agent_instance_type

  agent_url              = var.agent_url
  agent_notices_url      = var.agent_notices_url
  signing_public_key_b64 = var.signing_public_key_b64
  agent_api_endpoint     = var.agent_api_endpoint
  api_ca_cert_pem        = var.api_ca_cert_pem

  development_install_tailscale  = var.development_install_tailscale
  development_tailscale_auth_key = var.development_tailscale_auth_key

  instance_profile_arn = data.aws_cloudformation_stack.openbao.outputs["AgentInstanceProfileArn"]

  stack_ca_certificates = {
    "/etc/keepsmith/openbao-nodectl/server-ca.crt" = tls_self_signed_cert.openbao_nodectl_server_ca.cert_pem
    "/etc/keepsmith/node-exporter/server-ca.crt"   = tls_self_signed_cert.node_exporter_server_ca.cert_pem
  }

  // The OpenBao CA cert does not exist until keepsmith-bootstrap runs, so cannot
  // be reliably accessed with a Tofu data source.
  stack_env = {
    KEEPSMITH_OPENBAO_CLUSTER_URL                       = "https://${local.openbao_internal_fqdn}:8200"
    KEEPSMITH_OPENBAO_CA_CERT_PARAMETER_NAME            = data.aws_cloudformation_stack.openbao.outputs["OpenBaoCACertParameterName"]
    KEEPSMITH_OPENBAO_NODECTL_PORT                      = data.aws_cloudformation_stack.openbao.parameters["OpenBaoNodectlPort"]
    KEEPSMITH_OPENBAO_NODECTL_SERVER_CA_CERT_PATH       = "/etc/keepsmith/openbao-nodectl/server-ca.crt"
    KEEPSMITH_OPENBAO_NODECTL_SERVER_NAME               = local.openbao_nodectl_server_name
    KEEPSMITH_OPENBAO_NODE_EXPORTER_SERVER_CA_CERT_PATH = "/etc/keepsmith/node-exporter/server-ca.crt"
    KEEPSMITH_OPENBAO_NODE_EXPORTER_SERVER_NAME         = local.node_exporter_server_name
    KEEPSMITH_AWS_SNAPSHOTS_BUCKET_NAME                 = data.aws_cloudformation_stack.openbao.outputs["SnapshotsBucketName"]
    KEEPSMITH_AWS_AUDIT_LOGS_BUCKET_NAME                = data.aws_cloudformation_stack.openbao.outputs["AuditLogsBucketName"]
    KEEPSMITH_AWS_ROOT_CREDENTIALS_SECRET_NAME          = data.aws_cloudformation_stack.openbao.parameters["OpenBaoRootCredentialsSecretName"]
  }
}
