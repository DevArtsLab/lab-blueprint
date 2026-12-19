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

env_root=$(python3 -c 'import json,sys
print(json.load(open(sys.argv[1])).get("env","config/env"))' "$root/.workspace.json" 2>/dev/null || echo config/env)
for d in "$root/$env_root/projects"/*/; do
  [ -d "$d" ] || continue
  slug=${d%/}; slug=${slug##*/}
  if [ ! -d "$root/$slug" ]; then
    orphan=$((orphan+1))
    echo "ORPHAN  $env_root/projects/$slug (env dir, no repo)"
  fi
done

echo "swept $checked: $nocheck missing check-env.sh, $orphan orphan env dirs, fail=$fail"
exit "$fail"
