#!/usr/bin/env bash
# Clean up: delete the five Cloud Run services and the three templates.
# Usage: ./scripts/99-cleanup.sh [--yes]
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
load_env
require PROJECT_ID
require_gcloud_auth

if [[ "${1:-}" != "--yes" ]]; then
  printf 'Delete the 5 Cloud Run services and the 3 templates in %s? Type yes: ' "$PROJECT_ID"
  read -r answer
  [[ "$answer" == "yes" ]] || die "Nothing deleted."
fi

for s in "${SERVICES[@]}"; do
  if gcloud run services describe "$s$SUFFIX" --region="$REGION" --project="$PROJECT_ID" --quiet >/dev/null 2>&1; then
    gcloud run services delete "$s$SUFFIX" --region="$REGION" --project="$PROJECT_ID" --quiet >/dev/null
    ok "Deleted service $s$SUFFIX"
  fi
done

# The Model Armor template points at the SDP templates, so it goes first.
for pair in "$MA_API/$(template_name)|$TEMPLATE_ID" \
            "$DLP_API/$(deidentify_name)|$DEIDENTIFY_ID" \
            "$DLP_API/$(inspect_name)|$INSPECT_ID"; do
  code="$(http_status "$(api DELETE "${pair%%|*}")")"
  case "$code" in
    200) ok "Deleted template ${pair#*|}" ;;
    404) ok "Template ${pair#*|} was already gone" ;;
    *)   warn "Couldn't delete ${pair#*|} (HTTP $code). Delete it in the console." ;;
  esac
done

ok "Clean. The image repository cloud-run-source-deploy keeps its images; delete it in Artifact Registry if you don't need it."
