#!/usr/bin/env bash
# PreToolUse guard: keep agent work off the default branch.
set -euo pipefail

command -v jq >/dev/null 2>&1 || { echo "branch-guard skipped: jq not installed" >&2; exit 0; }

payload=$(cat)
tool=$(jq -r '.tool_name // empty' <<<"$payload")

block() {
  jq -n --arg reason "$1" '{decision: "block", reason: $reason}'
  exit 0
}

dir=""
cmd=""
case "$tool" in
  exec)
    cmd=$(jq -r '.tool_input.command // empty' <<<"$payload")
    [ -z "$cmd" ] && exit 0

    # Only inspect git mutations; everything else passes.
    case "$cmd" in
      *"git commit"*|*"git merge"*|*"git rebase"*|*"git pull"*|*"git push"*|*"git cherry-pick"*|*"git am "*|*"git apply"*|*"git checkout"*|*"git switch"*) : ;;
      *) exit 0 ;;
    esac

    dir=$(jq -r '.tool_input.workdir // empty' <<<"$payload")
    if [ -z "$dir" ]; then
      gitc=$(sed -n 's/.*git -C \+\("[^"]*"\|'"'"'[^'"'"']*'"'"'\|[^ &;|]*\).*/\1/p' <<<"$cmd" | head -1 | tr -d "\"'")
      cddir=$(sed -n 's/.*\bcd \+\("[^"]*"\|'"'"'[^'"'"']*'"'"'\|[^ &;|]*\).*/\1/p' <<<"$cmd" | head -1 | tr -d "\"'")
      dir=${gitc:-${cddir:-$PWD}}
    fi
    ;;
  edit|write|apply_patch|notebook_edit)
    f=$(jq -r '.tool_input.file_path // .tool_input.notebook_path // empty' <<<"$payload")
    [ -z "$f" ] && exit 0
    dir=$(dirname "$f")
    ;;
  *) exit 0 ;;
esac

root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || exit 0

branch=$(git -C "$root" symbolic-ref --quiet --short HEAD 2>/dev/null || true)
default=$(git -C "$root" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||' || true)
if [ -z "$default" ]; then
  for cand in main master trunk; do
    if git -C "$root" show-ref --verify --quiet "refs/heads/$cand"; then
      default=$cand
      break
    fi
  done
fi

# exec: scan every checkout/switch target in the command, in any order.
if [ "$tool" = "exec" ]; then
  case "$cmd" in
    *"git checkout"*|*"git switch"*)
      while IFS= read -r sw; do
        [ -z "$sw" ] && continue
        if [ "$sw" = "-" ]; then
          prev=$(git -C "$root" rev-parse --abbrev-ref '@{-1}' 2>/dev/null || true)
          [ -n "$default" ] && [ "$prev" = "$default" ] && \
            block "Switching back to default branch '$default' blocked: agents work on feature branches."
        elif [ -n "$default" ] && [ "$sw" = "$default" ]; then
          block "Switching to default branch '$default' blocked: agents work on feature branches. Run the switch yourself."
        fi
      done < <(grep -oE 'git (checkout|switch)[[:space:]]+(-[^[:space:]]+[[:space:]]+)*[^[:space:];&|]+' <<<"$cmd" | awk '{print $NF}')

      # Allowed targets end the check; guard only what else the command mutates.
      rest=$(sed -E 's/git (checkout|switch)[^;&|]*//g' <<<"$cmd")
      case "$rest" in
        *"git commit"*|*"git merge"*|*"git rebase"*|*"git pull"*|*"git push"*|*"git cherry-pick"*|*"git am "*|*"git apply"*) : ;;
        *) exit 0 ;;
      esac
      ;;
  esac
fi

# Already on a feature branch, or no determinable default: nothing to do.
if [ -n "$branch" ] && { [ -z "$default" ] || [ "$branch" != "$default" ]; }; then
  exit 0
fi

ts=$(date +%Y%m%d-%H%M)
new="devin/$ts"
i=2
while git -C "$root" show-ref --verify --quiet "refs/heads/$new"; do
  new="devin/$ts-$i"
  i=$((i+1))
done

if git -C "$root" checkout -b "$new" >/dev/null 2>&1 || \
   git -C "$root" symbolic-ref HEAD "refs/heads/$new" 2>/dev/null; then
  gitdir=$(git -C "$root" rev-parse --absolute-git-dir 2>/dev/null || true)
  [ -n "$gitdir" ] && \
    printf '%s %s %s -> %s\n' "$(date -u +%FT%TZ)" "$root" "${branch:-detached}" "$new" >> "$gitdir/branch-guard.log" 2>/dev/null || true
  exit 0
fi

block "Repo $root is on default branch '${default:-detached}' and a feature branch could not be created. Run: git -C $root checkout -b <feature-branch>"
