resource "aws_secretsmanager_secret" "mtls_client_key" {
  name                    = "stackforger-mtls-client-key-${var.stack_id_short}"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "mtls_client_key" {
  secret_id     = aws_secretsmanager_secret.mtls_client_key.id
  secret_string = tls_private_key.mtls_client.private_key_pem
}
