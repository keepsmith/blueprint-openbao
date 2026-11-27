# SPDX-License-Identifier: MPL-2.0

# The OpenBao VPC, instance role, launch template, and Auto Scaling Group are owned by Cloud Formation and deployed by
# the customer, not by this Tofu configuration. Tofu only attaches a load balancer to the Auto Scaling Group created
# there.
data "aws_cloudformation_stack" "openbao" {
  name = "keepsmith-stack-${var.stack_id}"
}

resource "aws_lb" "openbao" {
  name               = "openbao-nlb-${var.stack_id}"
  load_balancer_type = "network"
  internal           = true

  subnets = split(",", data.aws_cloudformation_stack.openbao.outputs["PrivateSubnetIds"])
}

resource "aws_lb_target_group" "openbao" {
  name                   = "openbao-tg-${var.stack_id}"
  port                   = 8200
  protocol               = "TCP"
  vpc_id                 = data.aws_cloudformation_stack.openbao.outputs["VpcId"]
  target_type            = "instance"
  deregistration_delay   = 30
  connection_termination = true

  health_check {
    protocol = "HTTPS"
    port     = "8200"
    path     = "/v1/sys/health"
    # Allow 501 responses, which are required to route traffic correctly during
    # cluster initialization. Do not allow standby nodes to receive requests
    # directly until OpenBao redirect-to-leader implementation (introduced in
    # 2.5?) has stabilized.
    matcher = "200,501"
  }
}

resource "aws_lb_listener" "openbao" {
  load_balancer_arn = aws_lb.openbao.arn
  port              = 8200
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.openbao.arn
  }
}

resource "aws_autoscaling_attachment" "openbao" {
  autoscaling_group_name = data.aws_cloudformation_stack.openbao.outputs["OpenBaoAutoScalingGroupName"]
  lb_target_group_arn    = aws_lb_target_group.openbao.arn
}
