data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_vpc" "this" {
  id = local.vpc_id
}

resource "aws_vpc" "this" {
  count = local.using_existing_vpc ? 0 : 1

  cidr_block                       = var.vpc_cidr
  enable_dns_support               = true
  enable_dns_hostnames             = true
  assign_generated_ipv6_cidr_block = true
}

resource "aws_internet_gateway" "this" {
  count = local.using_existing_vpc ? 0 : 1

  vpc_id = aws_vpc.this[0].id
}

resource "aws_egress_only_internet_gateway" "this" {
  count = local.using_existing_vpc ? 0 : 1

  vpc_id = aws_vpc.this[0].id
}

resource "aws_eip" "nat" {
  count  = local.using_existing_vpc ? 0 : 1
  domain = "vpc"
}

// TODO: high-availability
resource "aws_nat_gateway" "this" {
  count = local.using_existing_vpc ? 0 : 1

  allocation_id = aws_eip.nat[0].id
  subnet_id     = values(aws_subnet.public)[0].id
}

resource "aws_route_table" "private" {
  count  = local.using_existing_vpc ? 0 : 1
  vpc_id = aws_vpc.this[0].id

  # IPv4 via NAT
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this[0].id
  }

  # IPv6 via egress-only IGW
  route {
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.this[0].id
  }
}

resource "aws_subnet" "private" {
  for_each = local.using_existing_vpc ? toset([]) : toset(data.aws_availability_zones.available.names)

  vpc_id                          = aws_vpc.this[0].id
  availability_zone               = each.key
  assign_ipv6_address_on_creation = true
  cidr_block                      = cidrsubnet(aws_vpc.this[0].cidr_block, 5, index(data.aws_availability_zones.available.names, each.key)) # newbits = 5, 2048 IPs per subnet
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.this[0].ipv6_cidr_block, 8, index(data.aws_availability_zones.available.names, each.key))
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[0].id
}

resource "aws_route_table" "public" {
  count  = local.using_existing_vpc ? 0 : 1
  vpc_id = aws_vpc.this[0].id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this[0].id
  }

  route {
    ipv6_cidr_block = "::/0"
    gateway_id      = aws_internet_gateway.this[0].id
  }
}

resource "aws_subnet" "public" {
  for_each = local.using_existing_vpc ? toset([]) : toset(data.aws_availability_zones.available.names)

  vpc_id            = aws_vpc.this[0].id
  availability_zone = each.key
  cidr_block        = cidrsubnet(aws_vpc.this[0].cidr_block, 5, index(data.aws_availability_zones.available.names, each.key) + 10)
  ipv6_cidr_block   = cidrsubnet(aws_vpc.this[0].ipv6_cidr_block, 8, index(data.aws_availability_zones.available.names, each.key) + 10)
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public[0].id
}

resource "aws_security_group" "openbao" {
  name   = "openbao-${var.stack_id}"
  vpc_id = local.vpc_id

  ingress {
    description = "OpenBao listener"
    from_port   = 8200
    to_port     = 8200
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.this.cidr_block]
  }

  ingress {
    description = "OpenBao cluster listener"
    from_port   = 8201
    to_port     = 8201
    protocol    = "tcp"
    self        = true
  }

  egress {
    description      = "AWS APIs and artifact downloads"
    from_port        = 443
    to_port          = 443
    protocol         = "tcp"
    cidr_blocks      = ["0.0.0.0/0"]
    ipv6_cidr_blocks = ["::/0"]
  }

  dynamic "egress" {
    for_each = local.api_endpoint_ports

    content {
      description      = "Keepsmith API"
      from_port        = egress.value
      to_port          = egress.value
      protocol         = "tcp"
      cidr_blocks      = ["0.0.0.0/0"]
      ipv6_cidr_blocks = ["::/0"]
    }
  }

  egress {
    description = "OpenBao listener"
    from_port   = 8200
    to_port     = 8200
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.this.cidr_block]
  }

  egress {
    description = "OpenBao cluster listener"
    from_port   = 8201
    to_port     = 8201
    protocol    = "tcp"
    self        = true
  }

  egress {
    description = "DNS over UDP"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = [data.aws_vpc.this.cidr_block]
  }

  egress {
    description = "DNS over TCP"
    from_port   = 53
    to_port     = 53
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.this.cidr_block]
  }
}
