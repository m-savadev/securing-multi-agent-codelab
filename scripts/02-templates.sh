#!/usr/bin/env bash
# Fast lane for steps 3 and 4: create both Sensitive Data Protection templates and the
# Model Armor template with the same settings as the console steps. Safe to re-run:
# templates you already made (in the console or here) are kept, apart from adding the
# name-in-email rule to an inspect template that lacks it.
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
load_env
require PROJECT_ID
require_gcloud_auth

# ensure NAME GET_URL POST_URL JSON: create it only if it isn't there yet.
# When it's already there, FOUND holds its JSON.
FOUND=""
ensure() {
  local name="$1" get_url="$2" post_url="$3" body="$4" r code
  FOUND=""
  r="$(api GET "$get_url")"
  code="$(http_status "$r")"
  if [[ "$code" == 200 ]]; then
    ok "$name already exists"
    FOUND="$(http_body "$r")"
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

# The "aline" in aline@mail.com is also a PERSON_NAME. Drop a name match that sits inside
# an email address, so the redacted text doesn't read [redacted][redacted].
NAME_IN_EMAIL_RULE='{"infoTypes": [{"name": "PERSON_NAME"}], "rules": [{"exclusionRule": {
  "excludeInfoTypes": {"infoTypes": [{"name": "EMAIL_ADDRESS"}]},
  "matchingType": "MATCHING_TYPE_PARTIAL_MATCH"}}]}'

info "The safe, part 1: inspect template (the eyes)"
ensure "$INSPECT_ID" "$DLP_API/$(inspect_name)" "$DLP_API/$PARENT/inspectTemplates" "$(cat <<EOF
{"templateId": "$INSPECT_ID",
 "inspectTemplate": {
   "displayName": "Sensitive Data Inspector",
   "inspectConfig": {"infoTypes": [
     {"name": "CREDIT_CARD_NUMBER"}, {"name": "GOVERNMENT_ID"}, {"name": "PERSON_NAME"},
     {"name": "EMAIL_ADDRESS"}, {"name": "STREET_ADDRESS"}, {"name": "SECURITY_DATA"}],
     "ruleSet": [$NAME_IN_EMAIL_RULE]}}}
EOF
)"

# Templates made before this rule existed (or in the console without it) get it added,
# keeping everything else in them, such as the bonus step's Rwandan phone detector.
if [[ -n "$FOUND" && "$FOUND" != *exclusionRule* ]]; then
  patch="$(python3 - "$FOUND" "$NAME_IN_EMAIL_RULE" <<'PY'
import json, sys
template, rule = json.loads(sys.argv[1]), json.loads(sys.argv[2])
config = template.get("inspectConfig", {})
names = {t.get("name") for t in config.get("infoTypes", [])}
if {"PERSON_NAME", "EMAIL_ADDRESS"} <= names:
    config["ruleSet"] = config.get("ruleSet", []) + [rule]
    print(json.dumps({"inspectTemplate": {"inspectConfig": config}, "updateMask": "inspectConfig"}))
PY
)"
  if [[ -n "$patch" ]]; then
    r="$(api PATCH "$DLP_API/$(inspect_name)" "$patch")"
    if [[ "$(http_status "$r")" == 200 ]]; then
      ok "Added the rule that stops a name inside an email address counting twice"
    else
      warn "Couldn't add the email rule (HTTP $(http_status "$r")). Add it in the console: Build the safe, inspect template, step 4."
    fi
  fi
fi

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
