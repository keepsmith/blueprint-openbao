# The NAT gateway is deliberately managed by Tofu at deploy time to reduce cost impact. All other network components are
# owned and provisioned by CloudFormation.
resource "aws_eip" "nat" {
  domain = "vpc"
}

# TODO: high-availability
resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = data.aws_cloudformation_stack.openbao.outputs["PublicSubnetId"]
}

resource "aws_route" "private_default" {
  route_table_id         = data.aws_cloudformation_stack.openbao.outputs["PrivateRouteTableId"]
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this.id
}
