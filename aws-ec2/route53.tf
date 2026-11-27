# SPDX-License-Identifier: MPL-2.0

resource "aws_route53_record" "openbao" {
  zone_id = data.aws_cloudformation_stack.openbao.outputs["OpenBaoHostedZoneId"]
  name    = local.openbao_internal_fqdn
  type    = "A"

  alias {
    name                   = aws_lb.openbao.dns_name
    zone_id                = aws_lb.openbao.zone_id
    evaluate_target_health = true
  }
}
