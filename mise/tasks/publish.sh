#!/usr/bin/env bash
# shellcheck disable=SC2154 # usage_* variables are injected by mise
#MISE description="Trigger a CF template publish for an environment on its associated branch."
#USAGE arg "env" help="Environment to publish for: production, staging, or development"
# SPDX-License-Identifier: MPL-2.0

set -euo pipefail

case "${usage_env:-}" in
  production) branch="main" ;;
  staging)    branch="staging" ;;
  development) branch="development" ;;
  *)
    echo "Usage: mise run publish --env production|staging|development" >&2
    exit 1
    ;;
esac

echo "Triggering publish on keepsmith/blueprint-openbao@${branch}..."
gh workflow run publish.yml \
  --repo keepsmith/blueprint-openbao \
  --ref "${branch}" \
  --field force=true
