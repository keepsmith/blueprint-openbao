#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0

set -euo pipefail

# Publish CloudFormation templates to S3.
#
# Only publishes templates that have actually changed compared to the
# previous commit.
#
# Required environment variables:
#   BUCKET           S3 bucket name (e.g. keepsmith-cf-templates)
#   TYPE             Stack type (e.g. openbao)
#   MODULE           Stack module (e.g. aws-ec2)
#
# Optional:
#   BEFORE_SHA       SHA of the previous commit
#   FORCE            Set to 1 to publish all templates, skipping change detection

BEFORE_SHA="${BEFORE_SHA:-}"
FORCE="${FORCE:-}"

# Resolve the commit range to diff against.
PARENT_SHA=""
if [ -n "$BEFORE_SHA" ] && [ "$BEFORE_SHA" != "0000000000000000000000000000000000000000" ]; then
  if git rev-parse --quiet --verify "${BEFORE_SHA}^{commit}" >/dev/null 2>&1; then
    PARENT_SHA="$BEFORE_SHA"
  fi
fi

# Fallback for local testing: diff against previous commit
if [ -z "$PARENT_SHA" ] && git rev-parse --quiet --verify HEAD~1 >/dev/null 2>&1; then
  PARENT_SHA="HEAD~1"
fi

# Resolve parent to a full SHA for the log (PARENT_SHA might be a relative ref)
if [ -n "$PARENT_SHA" ]; then
  PARENT_SHA="$(git rev-parse "$PARENT_SHA")"
fi

CHANNEL="${GITHUB_REF_NAME//\//-}"
GIT_SHA="$(git rev-parse HEAD)"
echo "Current:  ${GIT_SHA}"

if [ -n "$PARENT_SHA" ]; then
  echo "Previous: ${PARENT_SHA}"
  short_git="$(echo "$GIT_SHA" | head -c 12)"
  short_parent="$(echo "$PARENT_SHA" | head -c 12)"
  echo "Compare:  https://github.com/keepsmith/blueprint-openbao/compare/${short_parent}...${short_git}"
else
  echo "Previous: (none -- first publish for this channel or force push)"
fi

if [ "$FORCE" = "1" ]; then
  echo "Force publish requested, skipping change detection."
fi

TEMPLATES=(
  aws-ec2/cloud-formation-templates/vpc-new.yml
  aws-ec2/cloud-formation-templates/vpc-existing.yml
)

published=false

for file in "${TEMPLATES[@]}"; do
  filename="$(basename "$file")"

  if [ "$FORCE" != "1" ] && [ -n "$PARENT_SHA" ]; then
    if git diff --quiet "$PARENT_SHA" HEAD -- "$file"; then
      echo "  → $filename: no change, skipping"
      continue
    else
      diff_status=$? # should be 1
      if [ "$diff_status" -ne 1 ]; then
        exit "$diff_status"
      fi
    fi
  fi

  echo "  → $filename: publishing at $GIT_SHA"

  # Versioned copy to keep a history of published SHAs
  aws s3 cp "$file" "s3://${BUCKET}/${TYPE}/${MODULE}/${GIT_SHA}/${filename}"

  # Update latest reference with the git SHA as S3 metadata
  aws s3 cp \
    --metadata "{\"git-sha\":\"${GIT_SHA}\"}" \
    --metadata-directive REPLACE \
    "$file" "s3://${BUCKET}/${TYPE}/${MODULE}/latest/${CHANNEL}/${filename}"

  published=true
done

if [ "$published" = false ]; then
  echo "No template files changed, nothing published."
fi
