resource "aws_route53_zone" "internal" {
  name = var.openbao_internal_zone

  vpc {
    vpc_id = data.aws_cloudformation_stack.openbao.outputs["VpcId"]
  }
}

resource "aws_route53_record" "internal_soa" {
  zone_id         = aws_route53_zone.internal.zone_id
  name            = var.openbao_internal_zone
  type            = "SOA"
  ttl             = 60
  allow_overwrite = true

  records = [
    "${aws_route53_zone.internal.name_servers[0]} awsdns-hostmaster.amazon.com. 1 7200 900 1209600 60",
  ]
}

resource "aws_route53_record" "openbao" {
  zone_id = aws_route53_zone.internal.zone_id
  name    = local.openbao_internal_fqdn
  type    = "A"

  alias {
    name                   = aws_lb.openbao.dns_name
    zone_id                = aws_lb.openbao.zone_id
    evaluate_target_health = true
  }
}
