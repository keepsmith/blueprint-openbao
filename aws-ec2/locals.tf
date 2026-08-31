locals {
  api_endpoint_port     = tonumber(try(split(":", var.api_endpoint)[1], 443))
  api_endpoint_ports    = toset(contains([80, 443], local.api_endpoint_port) ? [] : [local.api_endpoint_port])
  openbao_internal_fqdn = "${var.openbao_internal_hostname}.${var.openbao_internal_zone}"
  private_subnet_ids    = local.using_existing_vpc ? var.existing_subnet_ids : [for s in aws_subnet.private : s.id]
  using_existing_vpc    = var.existing_vpc_id != ""
  vpc_id                = local.using_existing_vpc ? var.existing_vpc_id : aws_vpc.this[0].id
}
