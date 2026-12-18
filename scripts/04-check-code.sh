#!/usr/bin/env bash
# Done-when check for step 6: every Task is filled in and the code parses.
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"
require_lab

fail=0
left="$(grep -n "Task [1-5]:" "$LAB/app/main.py" "$LAB/app/frontend/app.js" "$LAB/app/safety_util.py" 2>/dev/null || true)"
if [[ -n "$left" ]]; then
  warn "Still to do:"
  printf '%s\n' "${left//$LAB\//    lab/}" >&2
  fail=1
else
  ok "Every Task is filled in"
fi

if grep -q "google-cloud-modelarmor" "$LAB/app/pyproject.toml"; then
  ok "Model Armor SDK is in app/pyproject.toml"
else
  warn "app/pyproject.toml doesn't list google-cloud-modelarmor yet"
  fail=1
fi

if python3 -m py_compile "$LAB/app/main.py" "$LAB/app/safety_util.py" 2>/tmp/py_compile.err; then
  ok "Python parses"
else
  warn "Python doesn't parse yet:"
  sed 's/^/    /' /tmp/py_compile.err >&2
  fail=1
fi

if command -v node >/dev/null 2>&1; then
  if node --check "$LAB/app/frontend/app.js" 2>/tmp/node_check.err; then
    ok "JavaScript parses"
  else
    warn "app/frontend/app.js doesn't parse yet:"
    sed 's/^/    /' /tmp/node_check.err >&2
    fail=1
  fi
fi

if (( fail )); then
  die "Not done yet. Fix the lines above, or run: make catch-up"
fi
ok "Code is ready"
info "Next: make run   (then make redteam in a second Cloud Shell tab)"
