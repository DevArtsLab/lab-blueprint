#!/usr/bin/env bash
# Sweep every child repo through its own env gate (scripts/check-env.sh).
# Exit 1 if any repo misses a declared secret. Read-only; never prints values.
set -uo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
fail=0 checked=0 nocheck=0 orphan=0

has_secrets() {
  python3 -c 'import json,sys
sys.exit(0 if json.load(open(sys.argv[1])).get("secrets") else 1)' "$1"
}

for d in "$root"/*/; do
  repo=${d%/}; name=${repo##*/}
  [ -f "$repo/project.json" ] || continue
  if [ -f "$repo/scripts/check-env.sh" ]; then
    checked=$((checked+1))
    if out=$(bash "$repo/scripts/check-env.sh" 2>&1); then
      echo "ok      $name"
    else
      fail=1
      echo "MISS    $name"
      printf '%s\n' "$out" | sed 's/^/    /'
    fi
  elif has_secrets "$repo/project.json"; then
    nocheck=$((nocheck+1))
    echo "NOCHECK $name (declares secrets, no scripts/check-env.sh)"
  fi
done

env_glob=$(python3 - "$root/.workspace.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
env = m.get("env", "env")
if "/" in env:
    sys.exit(f"check-env sweep: marker env '{env}' is a schema-1 path; migrate to schema 2 entity layout")
print(f"{m.get('store', 'config')}/projects/*/{env}")
PY
) || exit 1
for d in $env_glob; do
  [ -d "$d" ] || continue
  slug=$(basename "$(dirname "$d")")
  if [ ! -d "$root/$slug" ]; then
    orphan=$((orphan+1))
    echo "ORPHAN  ${d#"$root"/} (env dir, no repo)"
  fi
done

echo "swept $checked: $nocheck missing check-env.sh, $orphan orphan env dirs, fail=$fail"
exit "$fail"
