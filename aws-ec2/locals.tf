locals {
  manages_network = contains(keys(data.aws_cloudformation_stack.openbao.outputs), "PublicSubnetId")

  openbao_internal_fqdn = data.aws_cloudformation_stack.openbao.outputs["OpenBaoDnsName"]
}
