#!/usr/bin/env bash
# Reports git changes made outside the session (e.g. Desktop UI actions) as additionalContext each turn.
set -euo pipefail

command -v jq >/dev/null 2>&1 || { echo "git-activity skipped: jq not installed" >&2; exit 0; }

payload=$(cat)
event=$(printf '%s' "$payload" | jq -r '.hook_event_name // empty')

cd "${DEVIN_PROJECT_DIR:-$PWD}"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

snapdir="$(git rev-parse --git-dir)"
meta_snap="$snapdir/devin-git-activity-snapshot"
delta=""
fresh=0
[ ! -f "$meta_snap" ] && fresh=1
# Epoch marker anchors "repo appeared" detection; written once, never rewritten.
epoch="$snapdir/devin-git-activity-epoch"
[ -e "$epoch" ] || : > "$epoch" 2>/dev/null || true
base_birth=$(stat -f %B "$epoch" 2>/dev/null || stat -c %W "$epoch" 2>/dev/null || echo 0)

# write_snap <file> <branch> <head> <status>: atomic via tmp+mv so concurrent runs never see torn files.
write_snap() {
  local t="$1.tmp.$$"
  { printf '%s\n%s\n' "$2" "$3"; printf '%s\n' "$4"; } > "$t" 2>/dev/null && mv -f "$t" "$1" 2>/dev/null || rm -f "$t" 2>/dev/null
  return 0
}

# report <dir> <line-prefix> <snapshot-file>: prints the repo's delta to stdout.
report() {
  local dir=$1 pfx=$2 snap=$3 d=""
  local head branch status raw old_head old_branch old_status commits added removed

  head=$(git -C "$dir" rev-parse --verify -q HEAD 2>/dev/null || true)
  [ -z "$head" ] && head="none"
  raw=$(git -C "$dir" status --porcelain=v1 -b 2>/dev/null || true)
  branch=${raw%%$'\n'*}
  branch=${branch#\#\# }
  branch=${branch#No commits yet on }
  status=$(printf '%s\n' "$raw" | tail -n +2)
  [ -z "$branch" ] && branch="unknown"

  if [ "$event" = "SessionStart" ]; then
    write_snap "$snap" "$branch" "$head" "$status"
    return 0
  fi

  if [ ! -f "$snap" ]; then
    if [ "$dir" != "." ] && [ "$fresh" = 0 ]; then
      created=$(stat -f %B "$dir" 2>/dev/null || stat -c %W "$dir" 2>/dev/null || echo 0)
      [ "${created:-0}" -gt "${base_birth:-0}" ] && printf '%b' "${pfx}repo appeared\n"
    fi
    write_snap "$snap" "$branch" "$head" "$status"
    return 0
  fi

  old_branch=$(sed -n '1p' "$snap")
  old_head=$(sed -n '2p' "$snap")
  old_status=$(tail -n +3 "$snap")

  # Older snapshots stored the hash on line 1, or got torn mid-write; re-baseline silently.
  if [[ "$old_branch" =~ ^([0-9a-f]{40}|none)$ ]] || ! [[ "$old_head" =~ ^([0-9a-f]{40}|none)$ ]]; then
    write_snap "$snap" "$branch" "$head" "$status"
    return 0
  fi

  if [ "$head" != "$old_head" ]; then
    commits=$(git -C "$dir" log --oneline --no-decorate "$old_head..$head" 2>/dev/null | head -20 || true)
    if [ -n "$commits" ]; then
      d+="New commits (from outside the session):\n$commits\n"
    else
      d+="HEAD moved: ${old_head:0:8} -> ${head:0:8} (reset, amend, or checkout)\n"
    fi
  fi

  if [ "$branch" != "$old_branch" ]; then
    d+="Branch changed: $old_branch -> $branch\n"
  fi

  if [ "$status" != "$old_status" ]; then
    added=$(comm -13 <(printf '%s\n' "$old_status" | sort) <(printf '%s\n' "$status" | sort) || true)
    removed=$(comm -23 <(printf '%s\n' "$old_status" | sort) <(printf '%s\n' "$status" | sort) || true)
    [ -n "$added" ] && d+="Working tree changes (staged/modified/untracked):\n$added\n"
    [ -n "$removed" ] && d+="Resolved/reverted entries:\n$removed\n"
  fi

  if [ -n "$d" ] && [ -n "$pfx" ]; then
    d=$(printf '%b' "$d" | sed "s|^|$pfx|")
  fi
  printf '%b' "$d"

  write_snap "$snap" "$branch" "$head" "$status"
}

# Child dirs that are their own repos get the same snapshot treatment, tagged by name;
# scans run in parallel so the whole sweep stays near single-repo cost.
tmpdir=$(mktemp -d 2>/dev/null || mktemp -d -t git-activity)
report "." "" "$meta_snap" > "$tmpdir/00-meta.out" &

for d in */; do
  d=${d%/}
  [ -L "$d" ] && continue
  [ -e "$d/.git" ] || continue
  safe=${d//[^a-zA-Z0-9._-]/_}
  report "$d" "$d: " "$snapdir/devin-git-activity-snapshot-$safe" > "$tmpdir/$safe.out" &
done
wait

for f in "$tmpdir"/*.out; do
  [ -s "$f" ] && { delta+=$(cat "$f"); delta+=$'\n'; }
done
rm -rf "$tmpdir" 2>/dev/null || true

# Repos present in snapshots but gone from disk are reported once, then dropped.
if [ "$event" != "SessionStart" ] && [ "$fresh" = 0 ]; then
  for s in "$snapdir"/devin-git-activity-snapshot-*; do
    [ -e "$s" ] || continue
    case "$s" in *.tmp.*) continue ;; esac
    name=${s##*/devin-git-activity-snapshot-}
    if [ ! -e "$name/.git" ]; then
      delta+="$name: repo removed\n"
      rm -f "$s" 2>/dev/null || true
    fi
  done
fi

if [ -n "$delta" ]; then
  printf '%b' "$delta" | \
    jq -Rs 'sub("\n$";"") | {hookSpecificOutput: {hookEventName: "UserPromptSubmit", additionalContext: ("Git activity outside this session:\n" + .)}}'
fi
