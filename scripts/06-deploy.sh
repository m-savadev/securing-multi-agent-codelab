#!/usr/bin/env bash
# Step 9: ship all five services to Cloud Run with Google's deploy.sh, after checking
# everything it needs is in place.
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
load_env
require PROJECT_ID PROJECT_NUMBER TEMPLATE_NAME
require_gcloud_auth
require_lab
require_apis run cloudbuild artifactregistry compute modelarmor aiplatform iamcredentials

"$ROOT/scripts/04-check-code.sh" >/dev/null || die "Finish step 6 first (or run: make catch-up), then: make deploy"
ok "Code is ready"

r="$(api GET "$MA_API/$TEMPLATE_NAME")"
[[ "$(http_status "$r")" == 200 ]] || die "Model Armor template $TEMPLATE_ID isn't in $REGION yet. Run: make templates"
ok "Model Armor template found"

wait_for_compute_sa 6 10 || die "$(compute_sa) doesn't exist yet. Run: make apis"
SA="serviceAccount:$(compute_sa)"

# The services build and run as the default compute service account. Many projects give it
# Editor automatically, but newer organisations don't, so grant exactly what it needs.
info "Granting the services' account the roles it needs (safe to repeat)"
for role in roles/run.builder roles/aiplatform.user roles/modelarmor.user roles/run.invoker \
            roles/logging.logWriter roles/cloudtrace.agent; do
  retry 3 15 gcloud projects add-iam-policy-binding "$PROJECT_ID" \
    --member="$SA" --role="$role" --condition=None --quiet >/dev/null 2>&1 \
    || warn "Couldn't grant $role. If the deploy fails on permissions, ask a project owner to grant it."
done

# Source deploys store images in this repository. Creating it now avoids a Y/n prompt mid-deploy.
if ! gcloud artifacts repositories describe cloud-run-source-deploy --location="$REGION" --project="$PROJECT_ID" --quiet >/dev/null 2>&1; then
  info "Creating the image repository cloud-run-source-deploy"
  gcloud artifacts repositories create cloud-run-source-deploy --repository-format=docker \
    --location="$REGION" --project="$PROJECT_ID" --quiet >/dev/null
fi

info "Deploying five services. Builds take 10 minutes or more; you can keep going meanwhile."
(cd "$LAB" && ./deploy.sh)

url="$(gcloud run services describe "course-creator$SUFFIX" --region="$REGION" --project="$PROJECT_ID" --format='value(status.url)' --quiet 2>/dev/null || true)"
[[ -n "$url" ]] || die "Deploy finished but the app's URL isn't there. $(hint_for "")"
set_env APP_URL "$url"
ok "Live at $url"
info "Next: make redteam URL=$url"
