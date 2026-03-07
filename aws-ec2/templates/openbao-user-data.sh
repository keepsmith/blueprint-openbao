#!/usr/bin/env bash

set -euo pipefail

export AGENT_URL="${agent_url}"
export API_CA_CERT_PEM="${api_ca_cert_pem}"
export API_ENDPOINT="${api_endpoint}"
export API_INSECURE_TLS_NONE="${api_insecure_tls_none}"
export API_MTLS_CLIENT_CERT_PEM="${mtls_client_cert_pem}"
export API_MTLS_CLIENT_KEY_PEM="${mtls_client_key_pem}"
export AWS_REGION="${region}"
export HOME=/root
export KMS_SEAL_KEY_ARN="${kms_seal_key_arn}"
export OPENBAO_CA_CERT_PEM="${openbao_ca_cert_pem}"
export OPENBAO_CA_PRIVATE_KEY_PEM="${openbao_ca_private_key_pem}"
export OPENBAO_DNS_NAME="${openbao_dns_name}"
export OPENBAO_GITHUB_DEB_PATH="${openbao_github_deb_path}"
export OPENBAO_INSTANCE_ROLE_ARN="${openbao_instance_role_arn}"
export OPENBAO_RECOVERY_SHARES="${openbao_recovery_shares}"
export OPENBAO_RECOVERY_THRESHOLD="${openbao_recovery_threshold}"
export OPENBAO_ROOT_CREDENTIALS_SECRET_NAME="${openbao_root_credentials_secret_name}"
export OPENBAO_VERSION="${openbao_version_install}"
export SNAPSHOTS_BUCKET_NAME="${snapshots_bucket_name}"
export STACK_ID="${stack_id}"
export STACK_ID_SHORT="${stack_id_short}"
export STATE_BUCKET_NAME="${state_bucket_name}"
export TAILSCALE_AUTH_KEY="${tailscale_auth_key}"
export TAILSCALE_INSTALL="${insecure_install_tailscale}"

cd /tmp
curl --retry 5 --retry-delay 5 --retry-all-errors --fail --silent --show-error --location --output stackforger-bootstrap "${bootstrap_url}"
install -m 0744 stackforger-bootstrap /usr/local/bin/stackforger-bootstrap
rm stackforger-bootstrap
stackforger-bootstrap
