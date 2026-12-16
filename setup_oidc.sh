#!/usr/bin/env bash
# Create a dedicated, repository-bound identity for DNS state.
set -euo pipefail
umask 077

: "${PROJECT_ID:?Set PROJECT_ID to the state bucket project}"
: "${DNS_STATE_BUCKET:?Set DNS_STATE_BUCKET to the existing state bucket name}"
: "${GITHUB_REPOSITORY:?Set GITHUB_REPOSITORY to owner/repository}"
number=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')
bucket_project=$(gcloud storage buckets describe "gs://$DNS_STATE_BUCKET" --raw --format='value(projectNumber)')
[[ "$bucket_project" == "$number" ]] || { echo "State bucket project mismatch" >&2; exit 1; }

repo_id=$(gh api "repos/$GITHUB_REPOSITORY" --jq .id)
owner_id=$(gh api "repos/$GITHUB_REPOSITORY" --jq .owner.id)
[[ "$repo_id" =~ ^[0-9]+$ && "$owner_id" =~ ^[0-9]+$ ]]
pool="dns-${repo_id}"
provider=main
sa_name="dns-state-${repo_id}"
sa="$sa_name@$PROJECT_ID.iam.gserviceaccount.com"
path="projects/$number/locations/global/workloadIdentityPools/$pool"
scope=(--location=global --project="$PROJECT_ID")
workflow="$GITHUB_REPOSITORY/.github/workflows/terraform.yml@refs/heads/main"
condition="assertion.repository_id == '$repo_id' && assertion.repository_owner_id == '$owner_id' && assertion.ref == 'refs/heads/main' && assertion.workflow_ref == '$workflow' && assertion.event_name in ['push','workflow_dispatch']"
mapping="google.subject=assertion.sub,attribute.repository_id=assertion.repository_id"

if ! gcloud iam service-accounts describe "$sa" --project="$PROJECT_ID" >/dev/null 2>&1; then
  gcloud iam service-accounts create "$sa_name" --project="$PROJECT_ID" --display-name="DNS state deployment"
fi
if ! gcloud iam workload-identity-pools describe "$pool" "${scope[@]}" >/dev/null 2>&1; then
  gcloud iam workload-identity-pools create "$pool" "${scope[@]}" --display-name="DNS main workflow"
fi
providers=(gcloud iam workload-identity-pools providers)
provider_args=("${scope[@]}" --workload-identity-pool="$pool")
operation=create-oidc
if "${providers[@]}" describe "$provider" "${provider_args[@]}" >/dev/null 2>&1; then
  operation=update-oidc
fi
"${providers[@]}" "$operation" "$provider" "${provider_args[@]}" \
  --issuer-uri=https://token.actions.githubusercontent.com \
  --attribute-mapping="$mapping" --attribute-condition="$condition" >/dev/null
gcloud iam service-accounts add-iam-policy-binding "$sa" --project="$PROJECT_ID" \
  --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/$path/attribute.repository_id/$repo_id" >/dev/null

# The bucket can also hold unrelated state. List access is bucket-wide, but
# restrict object reads, writes and lock deletion to this backend prefix.
gcloud storage buckets add-iam-policy-binding "gs://$DNS_STATE_BUCKET" \
  --member="serviceAccount:$sa" --role=roles/storage.objectAdmin \
  --condition="title=dns-state,expression=resource.name.startsWith('projects/_/buckets/$DNS_STATE_BUCKET/objects/dns/prod/')" >/dev/null
role_id="dnsStateList${repo_id}"
if ! gcloud iam roles describe "$role_id" --project="$PROJECT_ID" >/dev/null 2>&1; then
  gcloud iam roles create "$role_id" --project="$PROJECT_ID" \
    --title="List Terraform state objects" --permissions=storage.objects.list --stage=GA >/dev/null
fi
# A newly created custom role takes time to propagate to Cloud Storage.
for delay in 0 5 10 20 40; do
  sleep "$delay"
  if gcloud storage buckets add-iam-policy-binding "gs://$DNS_STATE_BUCKET" \
    --member="serviceAccount:$sa" --role="projects/$PROJECT_ID/roles/$role_id" --condition=None >/dev/null; then
    break
  fi
  if [[ "$delay" == 40 ]]; then exit 1; fi
done
printf '%s' "$path/providers/$provider" | gh secret set DNS_WIF_PROVIDER --repo "$GITHUB_REPOSITORY"
printf '%s' "$sa" | gh secret set DNS_WIF_SA_EMAIL --repo "$GITHUB_REPOSITORY"
printf '%s' "$DNS_STATE_BUCKET" | gh secret set DNS_STATE_BUCKET --repo "$GITHUB_REPOSITORY"
