locals {
  manages_network = contains(keys(data.aws_cloudformation_stack.openbao.outputs), "PublicSubnetId")

  openbao_internal_fqdn = "${var.openbao_internal_hostname}.${var.openbao_internal_zone}"
}
