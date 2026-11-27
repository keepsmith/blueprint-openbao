# SPDX-License-Identifier: MPL-2.0

provider "aws" {
  region = var.region

  dynamic "assume_role" {
    for_each = var.assume_customer_role ? [1] : []

    content {
      role_arn     = var.customer_role
      external_id  = var.customer_external_id
      session_name = "keepsmith-deploy"
      duration     = "1h"
    }
  }

  default_tags {
    tags = {
      ManagedBy         = "keepsmith"
      "keepsmith:stack" = var.stack_id
    }
  }
}
