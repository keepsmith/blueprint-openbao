resource "aws_s3_bucket_policy" "agent_state" {
  bucket = var.agent_state_bucket_name

  # Deny access to agent state bucket to non-instance role.
  # NOTE: the control plane role still requires limited access for bucket management via Tofu.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "DenyNonEC2InstanceRole"
        Effect    = "Deny"
        Principal = "*"
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:DeleteObjectVersion",
          "s3:ListBucketMultipartUploads",
          "s3:ListMultipartUploadParts",
          "s3:AbortMultipartUpload",
        ]
        Resource = [
          "arn:aws:s3:::${var.agent_state_bucket_name}",
          "arn:aws:s3:::${var.agent_state_bucket_name}/*",
        ]
        Condition = {
          StringNotEquals = {
            "aws:PrincipalArn" = aws_iam_role.openbao.arn
          }
        }
      },
    ]
  })
}
