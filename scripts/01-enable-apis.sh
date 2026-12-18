#!/usr/bin/env bash
# Step 2: turn on the Google Cloud services this codelab uses.
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
load_env
require PROJECT_ID PROJECT_NUMBER
require_gcloud_auth

APIS=(
  aiplatform.googleapis.com            # Gemini, through Agent Platform (formerly Vertex AI)
  modelarmor.googleapis.com            # the guard
  dlp.googleapis.com                   # Sensitive Data Protection, the safe
  run.googleapis.com                   # hosts the five services
  artifactregistry.googleapis.com      # stores their container images
  cloudbuild.googleapis.com            # builds the images from source
  iamcredentials.googleapis.com        # lets services call each other securely
  compute.googleapis.com               # creates the default service account Cloud Run uses
  iam.googleapis.com                   # lets the scripts check that account exists
  cloudresourcemanager.googleapis.com  # lets deploy grant roles
)

info "Enabling ${#APIS[@]} APIs (a minute or two the first time)..."
retry 3 20 gcloud services enable "${APIS[@]}" --project="$PROJECT_ID" \
  || die "Couldn't enable the APIs. $(hint_for PERMISSION_DENIED)"

if wait_for_compute_sa 18 10; then
  ok "Cloud Run's service account is ready: $(compute_sa)"
else
  warn "$(compute_sa) still doesn't exist after 3 minutes."
  die "Wait a minute and run: make apis. If it was deleted from this project, use a new project."
fi

ok "APIs enabled"
info "Next: create the templates (console, or the fast lane: make templates)"
