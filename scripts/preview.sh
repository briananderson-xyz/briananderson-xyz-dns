#!/usr/bin/env bash
# Compare two committed configurations without the GCS backend or cloud tokens.
set -euo pipefail
umask 077
base=${1:?base revision required}
head=${2:?head revision required}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Each test module must inherit the same mock providers and share in-memory
# state. Use the proposed lock file and the DNS tests' public example inputs.
for side in base head; do
  revision=$base
  if [[ "$side" == head ]]; then revision=$head; fi
  mkdir "$tmp/$side"
  git archive "$revision" | tar -x -C "$tmp/$side"
  rm "$tmp/$side/backend.tf" "$tmp/$side/provider.tf"
done
cp "$tmp/head/terraform.tf" "$tmp/head/.terraform.lock.hcl" "$tmp/"
mkdir "$tmp/tests"
sed '/^run /,$d' "$tmp/head/tests/dns.tftest.hcl" > "$tmp/tests/compare.tftest.hcl"
cat >> "$tmp/tests/compare.tftest.hcl" <<'HCL'
run "seed" {
  command   = apply
  state_key = "dns"
  module { source = "./base" }
}
run "baseline" {
  command   = plan
  state_key = "dns"
  module { source = "./base" }
}
run "proposed" {
  command   = plan
  state_key = "dns"
  module { source = "./head" }
}
HCL

terraform -chdir="$tmp" init -backend=false -input=false -lockfile=readonly >/dev/null
terraform -chdir="$tmp" test -json -verbose > "$tmp/events" || {
  echo 'Terraform mock comparison failed. Run scripts/preview.sh locally to investigate.' >&2
  jq -r 'select(.type == "diagnostic") | .diagnostic.summary' "$tmp/events" >&2
  exit 1
}
python3 scripts/plan-summary.py --preview < "$tmp/events"
