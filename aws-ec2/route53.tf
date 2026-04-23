resource "aws_route53_zone" "internal" {
  name = var.openbao_internal_zone

  vpc {
    vpc_id = local.vpc_id
  }
}

resource "aws_route53_record" "openbao_ha" {
  count   = var.openbao_high_availability ? 1 : 0
  zone_id = aws_route53_zone.internal.zone_id
  name    = local.openbao_internal_fqdn
  type    = "A"

  alias {
    name                   = aws_lb.openbao[0].dns_name
    zone_id                = aws_lb.openbao[0].zone_id
    evaluate_target_health = true
  }
}

resource "aws_route53_record" "openbao" {
  count   = var.openbao_high_availability ? 0 : 1
  zone_id = aws_route53_zone.internal.zone_id
  name    = local.openbao_internal_fqdn
  type    = "A"
  ttl     = 300
  records = [aws_instance.openbao[0].private_ip]
}
