provider "aws" {
  region = var.region

  dynamic "assume_role" {
    for_each = var.assume_customer_role ? [1] : []

    content {
      role_arn     = var.customer_role
      external_id  = var.customer_external_id
      session_name = "stackforger-deploy"
      duration     = "1h"
    }
  }

  default_tags {
    tags = {
      ManagedBy           = "stackforger"
      "stackforger:stack" = var.stack_id_short
    }
  }
}

resource "terraform_data" "ha_lock" {
  input = var.openbao_high_availability

  lifecycle {
    ignore_changes = [input]

    postcondition {
      condition     = self.output == var.openbao_high_availability
      error_message = "Changing openbao_high_availability after initial deployment is not supported"
    }
  }
}
