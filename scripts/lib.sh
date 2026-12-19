#!/usr/bin/env bash
# Shared helpers for the step scripts. Source it; don't run it.
# Settings here are used by the scripts that source this file:
# shellcheck disable=SC2034
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LAB="${LAB:-$ROOT/lab}"      # Google's starter app lives here (git-ignored)
ENV_FILE="$LAB/.env"         # run_local.sh and deploy.sh read this file too
REGION="us-central1"         # Model Armor, both SDP templates and Cloud Run all live here
export ROOT LAB ENV_FILE REGION

# Google's starter and finished app, pinned so the codelab never changes under you.
STARTER_REPO="https://github.com/h3xar0n/prai-roadshow-lab-3-starter"
STARTER_COMMIT="19910730977aecd2d9f186519da21a906669ffbc"
COMPLETE_RAW="https://raw.githubusercontent.com/h3xar0n/prai-roadshow-lab-3-complete/00b82d073b0aaf97c879c51e4bca43c46f974933"

INSPECT_ID="sensitive-data-inspector"
DEIDENTIFY_ID="sensitive-data-redactor"
TEMPLATE_ID="course-creator-security-policy"
SERVICES=(course-creator orchestrator judge content-builder researcher)
SUFFIX="-prod-ready-3"

info() { printf '\033[1;34m▶ %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

# Load lab/.env so every script sees the same settings, even after Cloud Shell reconnects.
load_env() {
  [[ -f "$ENV_FILE" ]] || die "No lab/.env yet. Run: make setup"
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
  PROJECT_ID="${GOOGLE_CLOUD_PROJECT:-}"
  export PROJECT_ID
}

require() {
  local v
  for v in "$@"; do
    [[ -n "${!v:-}" ]] || die "$v is empty in lab/.env. Run: make setup"
  done
}

# set_env KEY VALUE: add or replace one line in lab/.env
set_env() {
  local key="$1" value="$2" tmp
  touch "$ENV_FILE"
  tmp="$(mktemp)"
  grep -v "^${key}=" "$ENV_FILE" > "$tmp" || true
  printf '%s=%s\n' "$key" "$value" >> "$tmp"
  mv "$tmp" "$ENV_FILE"
  export "$key=$value"
}

# retry N SECONDS CMD...: IAM and new APIs can take a minute to catch up
retry() {
  local tries="$1" pause="$2" n=1
  shift 2
  until "$@"; do
    (( n >= tries )) && return 1
    warn "Attempt $n failed; retrying in ${pause}s (Google Cloud can take a minute to catch up)..."
    sleep "$pause"
    n=$((n + 1))
  done
}

# Cloud Shell sometimes loses its sign-in after a reconnect. Stop with the fix instead of
# failing halfway through a step.
active_account() {
  gcloud auth list --filter=status:ACTIVE --format='value(account)' 2>/dev/null | head -n1 || true
}

require_gcloud_auth() {
  local account known
  account="$(active_account)"
  if [[ -z "$account" && "${CLOUD_SHELL:-}" == true ]]; then
    # Cloud Shell asks you to Authorize the first time a command needs your credentials.
    info "If Cloud Shell asks you to Authorize, click Authorize"
    gcloud auth print-access-token >/dev/null 2>&1 || true
    account="$(active_account)"
  fi
  [[ -n "$account" ]] && return 0
  known="$(gcloud auth list --format='value(account)' 2>/dev/null | head -n1 || true)"
  if [[ -n "$known" ]]; then
    die "gcloud knows $known, but no account is active. Run: gcloud config set account $known
  then run this step again."
  fi
  die "gcloud isn't signed in. Run: gcloud auth login  (open the link, sign in, paste the code back)
  then run this step again."
}

# require_apis NAME...: stop if a service this step needs isn't on yet
require_apis() {
  local enabled api missing=()
  enabled="$(gcloud services list --enabled --project="$PROJECT_ID" --format='value(config.name)' --quiet 2>/dev/null)" \
    || die "Can't list the APIs on $PROJECT_ID. Check you're signed in (gcloud auth list) and the project ID is right."
  for api in "$@"; do
    grep -qx "${api}.googleapis.com" <<<"$enabled" || missing+=("$api")
  done
  (( ${#missing[@]} == 0 )) || die "Not enabled yet: ${missing[*]}. Run: make apis"
}

# Cloud Run builds and runs as the Compute Engine default service account. Google creates it
# only once the Compute Engine API is on, and it can take a minute to appear after that.
compute_sa() { echo "${PROJECT_NUMBER}-compute@developer.gserviceaccount.com"; }

wait_for_compute_sa() {  # TRIES PAUSE; returns 1 if it still doesn't exist
  local tries="${1:-12}" pause="${2:-10}" n=1
  until gcloud iam service-accounts describe "$(compute_sa)" --project="$PROJECT_ID" --quiet >/dev/null 2>&1; do
    (( n >= tries )) && return 1
    (( n == 1 )) && warn "Waiting for $(compute_sa) to appear (Compute Engine creates it after its API is on)..."
    sleep "$pause"
    n=$((n + 1))
  done
}

# Template resource names and REST endpoints
inspect_name()    { echo "projects/$PROJECT_ID/locations/$REGION/inspectTemplates/$INSPECT_ID"; }
deidentify_name() { echo "projects/$PROJECT_ID/locations/$REGION/deidentifyTemplates/$DEIDENTIFY_ID"; }
template_name()   { echo "projects/$PROJECT_ID/locations/$REGION/templates/$TEMPLATE_ID"; }
DLP_API="https://dlp.googleapis.com/v2"
MA_API="https://modelarmor.$REGION.rep.googleapis.com/v1"

# api METHOD URL [JSON]: prints the response body, then the HTTP status on the last line
api() {
  local method="$1" url="$2" data="${3:-}" token
  token="$(gcloud auth print-access-token 2>/dev/null)" || die "Couldn't get an access token. Run: gcloud auth login"
  local args=(-s -X "$method" -w '\n%{http_code}'
    -H "Authorization: Bearer $token"
    -H "x-goog-user-project: $PROJECT_ID"
    -H "Content-Type: application/json")
  [[ -n "$data" ]] && args+=(-d "$data")
  curl "${args[@]}" "$url" || printf '\n000'
}
http_status() { tail -n1 <<<"$1"; }
http_body()   { sed '$d' <<<"$1"; }

# Turn the most common Google Cloud errors into a one-line fix.
hint_for() {
  local text="$1"
  case "$text" in
    *SERVICE_DISABLED*|*"has not been used in project"*|*"is disabled"*)
      echo "An API isn't on yet. Run: make apis (then wait a minute)." ;;
    *PERMISSION_DENIED*|*"does not have permission"*|*403*)
      echo "Your account needs Owner or Editor on $PROJECT_ID, or an API isn't on yet (make apis)." ;;
    *NOT_FOUND*|*404*)
      echo "Not found. Check the template IDs and that everything is in $REGION. make templates recreates them." ;;
    *UNAUTHENTICATED*|*401*)
      echo "Your sign-in expired. Run: gcloud auth login" ;;
    *) echo "See the Troubleshooting step in the codelab." ;;
  esac
}

ensure_uv() {
  if ! command -v uv >/dev/null 2>&1 && [[ -f "$HOME/.local/bin/env" ]]; then
    # shellcheck disable=SC1091
    source "$HOME/.local/bin/env"
  fi
  if ! command -v uv >/dev/null 2>&1; then
    info "Installing uv (the Python package manager the app uses)"
    curl -LsSf https://astral.sh/uv/install.sh | sh >/dev/null
    # shellcheck disable=SC1091
    source "$HOME/.local/bin/env"
  fi
  command -v uv >/dev/null 2>&1 || die "uv isn't installed. Run: curl -LsSf https://astral.sh/uv/install.sh | sh"
}

require_lab() {
  [[ -d "$LAB/app" ]] || die "No lab/ folder yet. Run: make setup"
}
