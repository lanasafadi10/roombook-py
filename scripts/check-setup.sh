#!/usr/bin/env bash
# Checks that this machine is ready for the workshop. Changes nothing.
# Run from the repo folder:   bash scripts/check-setup.sh
fail=0
ok()  { printf '\033[32m[ OK ]\033[0m %s\n' "$1"; }
bad() { printf '\033[31m[FAIL]\033[0m %s\n       fix: %s\n' "$1" "$2"; fail=$((fail+1)); }

if command -v git >/dev/null; then ok "$(git --version)"; else bad 'git not found' 'install git'; fi
if command -v claude >/dev/null; then ok "claude $(claude --version 2>&1)"; else bad 'claude not found' 'curl -fsSL https://claude.ai/install.sh | bash   then open a new terminal'; fi

if [ -f pyproject.toml ]; then
  py=""
  for c in python3 python; do if [ -z "$py" ] && "$c" --version >/dev/null 2>&1; then py=$c; fi; done
  if [ -z "$py" ]; then bad 'python3 not found' 'install Python 3.11+'
  elif ! "$py" -c 'import sys; sys.exit(sys.version_info < (3, 11))'; then bad "$("$py" --version) is too old" 'install Python 3.11+'
  else
    ok "$("$py" --version)"
    if ! "$py" -c 'import pytest' 2>/dev/null; then bad 'pytest is not installed' "$py -m pip install -e '.[dev]'"
    elif out=$("$py" -m pytest -q 2>&1); then ok "tests: $(echo "$out" | tail -1)"
    else bad 'the repo tests do not pass' "$py -m pytest -q   and bring the output to the install clinic"; fi
  fi
elif [ -f package.json ]; then
  if ! command -v node >/dev/null; then bad 'node not found' 'install Node.js 20+'
  elif [ "$(node -p 'process.versions.node.split(".")[0]')" -lt 20 ]; then bad "node $(node --version) is too old" 'install Node.js 20+'
  else
    ok "node $(node --version)"
    if [ ! -d node_modules ]; then bad 'node_modules missing' 'npm install'
    elif npm test >/dev/null 2>&1; then ok 'tests: npm test passed'
    else bad 'the repo tests do not pass' 'npm test   and bring the output to the install clinic'; fi
  fi
else
  bad 'not in a roombook folder' 'cd into your roombook-py or roombook-ts clone first'
fi

if [ "$fail" -eq 0 ]; then printf '\nReady for the workshop.\n'; exit 0; fi
printf '\n%s problem(s). Fix them, or bring this screen to the install clinic.\n' "$fail"; exit 1
