resource "aws_secretsmanager_secret" "openbao_ca_key" {
  name                    = "stackforger-openbao-ca-key-${var.stack_id_short}"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "openbao_ca_key" {
  secret_id     = aws_secretsmanager_secret.openbao_ca_key.id
  secret_string = tls_private_key.openbao_ca.private_key_pem
}

resource "aws_secretsmanager_secret" "mtls_client_key" {
  name                    = "stackforger-mtls-client-key-${var.stack_id_short}"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "mtls_client_key" {
  secret_id     = aws_secretsmanager_secret.mtls_client_key.id
  secret_string = tls_private_key.mtls_client.private_key_pem
}
