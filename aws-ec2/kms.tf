resource "aws_kms_key" "openbao_seal" {
  description             = "OpenBao auto-unseal key"
  deletion_window_in_days = 30

  tags = {
    Name = "openbao-auto-unseal-key"
  }
}
