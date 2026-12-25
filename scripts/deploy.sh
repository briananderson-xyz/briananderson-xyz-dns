#!/usr/bin/env bash
set -euo pipefail
umask 077

# Running on main is the trust boundary. No PR code runs in this job.
verify_revision() {
  test "$GITHUB_REF" = refs/heads/main
  test "$(git rev-parse HEAD)" = "$GITHUB_SHA"
  test "$(git ls-remote --exit-code origin refs/heads/main | cut -f1)" = "$GITHUB_SHA"
}

verify_revision
: "${DNS_STATE_BUCKET:?}" "${TF_VAR_deployment:?}" "${TF_VAR_cloudflare_api_token:?}"
: "${TF_VAR_cloudflare_account_id:?}" "${TF_VAR_cloudflare_zone_id:?}"
: "${TF_VAR_mcp_gateway_bearer_token:?}" "${TF_VAR_origin_verify_token_prod:?}" "${TF_VAR_origin_verify_token_dev:?}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# GCS and provider diagnostics can include identifiers and state contents.
quiet_tf() {
  if ! terraform "$@" > "$tmp/output" 2>&1; then
    if [[ "$1" == apply ]]; then
      python3 scripts/check-header-phase.py apply-error < "$tmp/output"
    else
      echo "::error::Terraform $1 failed. Provider output withheld from public logs."
    fi
    exit 1
  fi
}

quiet_tf init -lockfile=readonly -input=false -backend-config="bucket=$DNS_STATE_BUCKET"
quiet_tf plan -lock-timeout=5m -no-color -input=false -out="$tmp/plan"
terraform show -json "$tmp/plan" 2>"$tmp/show-errors" |
  python3 scripts/plan-summary.py | tee -a "$GITHUB_STEP_SUMMARY"
terraform show -json "$tmp/plan" 2>"$tmp/show-errors" |
  python3 scripts/check-header-phase.py preflight

if [[ "$GITHUB_EVENT_NAME" == push || ( "$GITHUB_EVENT_NAME" == workflow_dispatch && -n "${REVIEWED_DIGEST:-}" ) ]]; then
  verify_revision
  quiet_tf apply -no-color -input=false -lock-timeout=5m "$tmp/plan"
  echo "Applied the checked plan for this main revision." >> "$GITHUB_STEP_SUMMARY"
  # Name servers are public. The registrar needs them before a new domain works.
  terraform output -json name_servers 2>"$tmp/show-errors" |
    jq -r 'to_entries[] | "Name servers for \(.key): \(.value | join(" "))"' | tee -a "$GITHUB_STEP_SUMMARY"
fi
