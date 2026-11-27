# SPDX-License-Identifier: MPL-2.0

# The NAT gateway is deliberately managed by Tofu at deploy time to reduce cost impact. It is only created when the
# CloudFormation stack provisioned the network. Customer-provided networks are expected to supply their own egress.
resource "aws_eip" "nat" {
  count = local.manages_network ? 1 : 0

  domain = "vpc"
}

# TODO: high-availability
resource "aws_nat_gateway" "this" {
  count = local.manages_network ? 1 : 0

  allocation_id = aws_eip.nat[0].id
  subnet_id     = data.aws_cloudformation_stack.openbao.outputs["PublicSubnetId"]
}

resource "aws_route" "private_default" {
  count = local.manages_network ? 1 : 0

  route_table_id         = data.aws_cloudformation_stack.openbao.outputs["PrivateRouteTableId"]
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[0].id
}
