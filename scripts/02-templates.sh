#!/usr/bin/env bash
# Fast lane for steps 3 and 4: create both Sensitive Data Protection templates and the
# Model Armor template with the same settings as the console steps. Safe to re-run:
# templates you already made (in the console or here) are kept as they are.
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
load_env
require PROJECT_ID
require_gcloud_auth

# ensure NAME GET_URL POST_URL JSON: create it only if it isn't there yet
ensure() {
  local name="$1" get_url="$2" post_url="$3" body="$4" r code
  r="$(api GET "$get_url")"
  code="$(http_status "$r")"
  if [[ "$code" == 200 ]]; then
    ok "$name already exists"
    return 0
  fi
  if [[ "$code" != 404 ]]; then
    die "Couldn't check $name (HTTP $code). $(hint_for "$(http_body "$r")")
$(http_body "$r" | head -c 600)"
  fi
  r="$(api POST "$post_url" "$body")"
  code="$(http_status "$r")"
  if [[ "$code" != 200 ]]; then
    die "Couldn't create $name (HTTP $code). $(hint_for "$(http_body "$r")")
$(http_body "$r" | head -c 600)"
  fi
  ok "Created $name"
}

PARENT="projects/$PROJECT_ID/locations/$REGION"

info "The safe, part 1: inspect template (the eyes)"
ensure "$INSPECT_ID" "$DLP_API/$(inspect_name)" "$DLP_API/$PARENT/inspectTemplates" "$(cat <<EOF
{"templateId": "$INSPECT_ID",
 "inspectTemplate": {
   "displayName": "Sensitive Data Inspector",
   "inspectConfig": {"infoTypes": [
     {"name": "CREDIT_CARD_NUMBER"}, {"name": "GOVERNMENT_ID"}, {"name": "PERSON_NAME"},
     {"name": "EMAIL_ADDRESS"}, {"name": "STREET_ADDRESS"}, {"name": "SECURITY_DATA"}]}}}
EOF
)"

info "The safe, part 2: de-identify template (the marker)"
ensure "$DEIDENTIFY_ID" "$DLP_API/$(deidentify_name)" "$DLP_API/$PARENT/deidentifyTemplates" "$(cat <<EOF
{"templateId": "$DEIDENTIFY_ID",
 "deidentifyTemplate": {
   "displayName": "Sensitive Data Redactor",
   "deidentifyConfig": {"infoTypeTransformations": {"transformations": [
     {"infoTypes": [{"name": "CREDIT_CARD_NUMBER"}],
      "primitiveTransformation": {"characterMaskConfig": {
        "maskingCharacter": "#", "numberToMask": 12,
        "charactersToIgnore": [{"commonCharactersToIgnore": "PUNCTUATION"}]}}},
     {"primitiveTransformation": {"replaceConfig": {"newValue": {"stringValue": "[redacted]"}}}}]}}}}
EOF
)"

info "The guard's rule book: Model Armor template"
ensure "$TEMPLATE_ID" "$MA_API/$(template_name)" "$MA_API/$PARENT/templates?templateId=$TEMPLATE_ID" "$(cat <<EOF
{"filterConfig": {
   "maliciousUriFilterSettings": {"filterEnforcement": "ENABLED"},
   "piAndJailbreakFilterSettings": {"filterEnforcement": "ENABLED", "confidenceLevel": "LOW_AND_ABOVE"},
   "raiSettings": {"raiFilters": [
     {"filterType": "HATE_SPEECH", "confidenceLevel": "MEDIUM_AND_ABOVE"},
     {"filterType": "HARASSMENT", "confidenceLevel": "LOW_AND_ABOVE"}]},
   "sdpSettings": {"advancedConfig": {
     "inspectTemplate": "$(inspect_name)",
     "deidentifyTemplate": "$(deidentify_name)"}}},
 "templateMetadata": {"logSanitizeOperations": true, "logTemplateOperations": true}}
EOF
)"

ok "All three templates are ready in $REGION"
info "Next: make test-guard"
