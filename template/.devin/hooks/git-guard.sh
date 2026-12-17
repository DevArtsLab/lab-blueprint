#!/usr/bin/env bash
# PreToolUse guard: hard-block destructive commands; ordinary git mutations use permissions.ask approval prompts.
set -euo pipefail

command -v jq >/dev/null 2>&1 || { echo "git-guard skipped: jq not installed" >&2; exit 0; }

payload=$(cat)
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // empty')
[ -z "$cmd" ] && exit 0

block() {
  jq -n --arg reason "$1" '{decision: "block", reason: $reason}'
  exit 0
}

# rm only counts at command position so "git rm" stays allowed.
if grep -oE '(^|[;&|]|sudo[[:space:]]+|xargs[[:space:]]+|-exec(dir)?[[:space:]]+)[[:space:]]*rm[[:space:]][^;&|]*' <<<"$cmd" | \
   grep -qE '(^|[[:space:]])-[[:alnum:]]*[rRd]|--recursive|--dir'; then
  block "Destructive delete blocked by lab policy: run recursive rm yourself or scope it to a single explicit path after user confirmation."
fi

case "$cmd" in
  *"find "*" -delete"*)
    block "Destructive delete blocked by lab policy: run find -delete yourself after user confirmation." ;;
esac

# push: single-dash cluster containing f, or --force*/--delete.
case "$cmd" in
  *"push"*)
    rest=${cmd#*push}
    if grep -oE '(^|[[:space:]])-[[:alnum:]]+' <<<"$rest" | grep -q 'f' || \
       grep -qE -- '--force|--delete' <<<"$rest"; then
      block "Force/destructive push blocked by lab policy: history rewriting requires the user to run it directly."
    fi
    ;;
esac

# clean: single-dash cluster containing f, or --force.
case "$cmd" in
  *"clean"*)
    rest=${cmd#*clean}
    if grep -oE '(^|[[:space:]])-[[:alnum:]]+' <<<"$rest" | grep -q 'f' || \
       grep -qE -- '--force' <<<"$rest"; then
      block "Working-tree destruction blocked by lab policy: clean discards untracked work; the user must run it."
    fi
    ;;
esac

# commit -n or a cluster containing n is --no-verify.
case "$cmd" in
  *"commit"*)
    grep -oE '(^|[[:space:]])-[[:alnum:]]+' <<<"$cmd" | grep -q 'n' && \
      block "Hook bypass blocked by lab policy: -n is --no-verify."
    ;;
esac

case "$cmd" in
  *"reset "*"--hard"*)
    block "Working-tree destruction blocked by lab policy: reset --hard discards uncommitted work; the user must run it." ;;
  *"checkout -- "*|*"checkout ."*|*"checkout -p"*|*"checkout --patch"*|*"restore "*)
    block "Checkout/restore of tracked files blocked by lab policy: it discards local changes; the user must run it." ;;
  *"branch -D"*|*"branch -d --force"*)
    block "Branch deletion blocked by lab policy." ;;
  *"stash drop"*|*"stash clear"*|*"stash pop"*)
    block "Stash destruction blocked by lab policy." ;;
  *"--no-verify"*|*"git config "*)
    block "Hook bypass and git config changes blocked by lab policy." ;;
esac

exit 0
