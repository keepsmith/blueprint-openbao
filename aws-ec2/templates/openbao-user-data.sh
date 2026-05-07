#!/usr/bin/env bash

set -euo pipefail

export AGENT_STATE_BUCKET_NAME="${agent_state_bucket_name}"
export AGENT_URL="${agent_url}"
export API_CA_CERT_PEM="${api_ca_cert_pem}"
export API_ENDPOINT="${api_endpoint}"
export API_MTLS_CLIENT_CERT_PEM="${mtls_client_cert_pem}"
export API_MTLS_CLIENT_KEY_PEM="${mtls_client_key_pem}"
export AWS_REGION="${region}"
export HOME=/root
export KMS_SEAL_KEY_ARN="${kms_seal_key_arn}"
export OPENBAO_AUDIT_LOGS_BUCKET_NAME="${audit_logs_bucket_name}"
export OPENBAO_CA_CERT_PEM="${openbao_ca_cert_pem}"
export OPENBAO_CA_PRIVATE_KEY_PEM="${openbao_ca_private_key_pem}"
export OPENBAO_DNS_NAME="${openbao_dns_name}"
export OPENBAO_GITHUB_DEB_PATH="${openbao_github_deb_path}"
export OPENBAO_INSTANCE_ROLE_ARN="${openbao_instance_role_arn}"
export OPENBAO_LOG_LEVEL="${openbao_log_level}"
export OPENBAO_RAFT_AUTOPILOT_DEAD_SERVER_LAST_CONTACT_THRESHOLD="${openbao_raft_autopilot_dead_server_last_contact_threshold}"
export OPENBAO_RAFT_AUTOPILOT_MIN_QUORUM="${openbao_raft_autopilot_min_quorum}"
export OPENBAO_RECOVERY_SHARES="${openbao_recovery_shares}"
export OPENBAO_RECOVERY_THRESHOLD="${openbao_recovery_threshold}"
export OPENBAO_ROOT_CREDENTIALS_SECRET_NAME="${openbao_root_credentials_secret_name}"
export OPENBAO_SNAPSHOTS_BUCKET_NAME="${snapshots_bucket_name}"
export OPENBAO_VERSION="${openbao_version_install}"
export STACK_ID="${stack_id}"
export STACK_ID_SHORT="${stack_id_short}"
export TAILSCALE_AUTH_KEY="${tailscale_auth_key}"
export TAILSCALE_INSTALL="${insecure_install_tailscale}"

mount_volume() {
  local device="$1"
  local mount_point="$2"

  while [ ! -b "$device" ]; do
    sleep 1
  done

  if ! blkid "$device"; then
    mkfs.ext4 -q "$device"
  fi

  mkdir -p "$mount_point"
  mount "$device" "$mount_point"
  echo "$device $mount_point ext4 defaults,nofail 0 2" >> /etc/fstab
}

mount_volume /dev/xvdf /var/log/openbao
mount_volume /dev/xvdg /opt/openbao

cd /tmp

curl --retry 25 --retry-delay 10 --retry-all-errors --fail --silent --show-error --location --output stackforger-bootstrap "${bootstrap_url}"
curl --retry 25 --retry-delay 10 --retry-all-errors --fail --silent --show-error --location --output stackforger-bootstrap.sig "${bootstrap_url}.sig"

GPG_HOME=$(mktemp -d)
chmod 700 "$GPG_HOME"
echo "${signing_public_key_b64}" | base64 -d > "$GPG_HOME/stackforger.asc"
gpg --homedir "$GPG_HOME" --import "$GPG_HOME/stackforger.asc"
gpg --homedir "$GPG_HOME" --verify stackforger-bootstrap.sig stackforger-bootstrap
rm -rf "$GPG_HOME"

install -m 0744 stackforger-bootstrap /usr/local/bin/stackforger-bootstrap
rm stackforger-bootstrap stackforger-bootstrap.sig
stackforger-bootstrap
