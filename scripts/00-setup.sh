#!/usr/bin/env bash
# Step 1: check your sign-in, pick the project, get Google's starter app and save lab/.env.
# Usage: ./scripts/00-setup.sh [PROJECT_ID]     Safe to re-run: your code edits are kept.
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
require_gcloud_auth

PROJECT_ID="${1:-$(gcloud config get-value project -q 2>/dev/null || true)}"
if [[ -z "$PROJECT_ID" || "$PROJECT_ID" == "(unset)" ]]; then
  die "No project selected. Run: gcloud config set project YOUR_PROJECT_ID
  (or: make setup PROJECT=YOUR_PROJECT_ID), then run this step again."
fi
gcloud config set project "$PROJECT_ID" --quiet >/dev/null 2>&1 || true

PROJECT_NUMBER="$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)' --quiet 2>/dev/null || true)"
[[ -n "$PROJECT_NUMBER" ]] || die "Can't open project $PROJECT_ID. Check the ID with: gcloud projects list"
gcloud config set run/region "$REGION" --quiet >/dev/null 2>&1 || true
ok "Project $PROJECT_ID ($PROJECT_NUMBER), region $REGION"

if [[ -d "$LAB" && ! -d "$LAB/.git" ]]; then
  die "lab/ is there but incomplete: an earlier setup was cut off (a full disk or a lost connection).
  Remove it and start again:  cd ~/securing-multi-agent-codelab && rm -rf lab && make setup"
fi
if [[ -d "$LAB/.git" ]]; then
  ok "Google's starter app is already in lab/ (your edits are kept)"
else
  info "Getting Google's starter app into lab/"
  git clone -q "$STARTER_REPO" "$LAB"
  git -C "$LAB" -c advice.detachedHead=false checkout -q "$STARTER_COMMIT"
  ok "Starter app ready in lab/"
fi
chmod +x "$LAB/run_local.sh" "$LAB/deploy.sh"

# Read the project from gcloud, never from $GOOGLE_CLOUD_PROJECT: Cloud Shell leaves that
# empty if you switched project after it started, which breaks paths as projects//locations.
set_env GOOGLE_GENAI_USE_VERTEXAI true
set_env GOOGLE_CLOUD_PROJECT "$PROJECT_ID"
set_env PROJECT_NUMBER "$PROJECT_NUMBER"
set_env GOOGLE_CLOUD_REGION "$REGION"
set_env GOOGLE_CLOUD_LOCATION "$REGION"
set_env TEMPLATE_NAME "$(template_name)"
ok "Saved lab/.env"
grep -E '^(GOOGLE_CLOUD_PROJECT|TEMPLATE_NAME)=' "$ENV_FILE" | sed 's/^/    /'

# Cloud Shell's home folder holds 5 GB. The lab needs about 1 GB, and a half-finished install
# on a full disk breaks in confusing ways, so check first.
need_kb=1500000
[[ -d "$LAB/.venv" ]] && need_kb=300000
free_kb="$(df -Pk "$HOME" 2>/dev/null | awk 'NR==2 {print $4}')"
if [[ -n "$free_kb" ]] && (( free_kb < need_kb )); then
  die "Only $((free_kb / 1024)) MB free in your home folder; this step needs about $((need_kb / 1024)) MB.
  Clear the package caches (safe, they download again):  rm -rf ~/.cache/uv ~/.cache/pip
  See what else is big:  du -h -d1 ~ | sort -h | tail
  Delete old workshop folders you're done with, then run: make setup"
fi

ensure_uv
info "Installing the agents' Python packages (about a minute the first time)"
(cd "$LAB" && uv sync -q)
ok "Setup done"
info "Next: make apis"
