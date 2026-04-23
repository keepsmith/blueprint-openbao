locals {
  openbao_internal_fqdn = "${var.openbao_internal_hostname}.${var.openbao_internal_zone}"
  private_subnet_ids    = local.using_existing_vpc ? var.existing_subnet_ids : [for s in aws_subnet.private : s.id]
  using_existing_vpc    = var.existing_vpc_id != ""
  vpc_id                = local.using_existing_vpc ? var.existing_vpc_id : aws_vpc.this[0].id
}
