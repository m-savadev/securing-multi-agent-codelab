#!/usr/bin/env bash
# Behind? This does step 6 for you: adds the Model Armor SDK, copies safety_util.py from
# Google's finished app and fills in every Task you haven't done yet. Your own edits are kept.
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
require_lab
ensure_uv

if grep -q "google-cloud-modelarmor" "$LAB/app/pyproject.toml"; then
  ok "Model Armor SDK already in app/pyproject.toml"
else
  info "Adding the Model Armor SDK to app/pyproject.toml"
  (cd "$LAB/app" && uv add -q "google-cloud-modelarmor==0.4.0")
fi

if grep -q "def parse_model_armor_response" "$LAB/app/safety_util.py" 2>/dev/null; then
  ok "app/safety_util.py already has the parser"
else
  info "Copying app/safety_util.py from Google's finished app"
  curl -fsSL "$COMPLETE_RAW/app/safety_util.py" -o "$LAB/app/safety_util.py" \
    || die "Couldn't download safety_util.py. Check your connection and run: make catch-up"
fi

info "Filling in the Task placeholders"
python3 "$ROOT/tools/apply_snippets.py" "$LAB"
"$ROOT/scripts/04-check-code.sh"
