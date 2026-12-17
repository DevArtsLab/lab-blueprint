# .devin

Devin agent config for this repo: permissions plus lifecycle hooks.

## Requirements

- bash, jq, git on PATH (jq via Brewfile or `brew install jq`)
- hooks fail open with a stderr warning when jq is missing

## Files

| File | Purpose |
|---|---|
| `config.json` | permission allow/deny lists |
| `hooks.v1.json` | hook event wiring |
| `hooks/branch-guard.sh` | PreToolUse: keep agent work off the default branch |
| `hooks/git-guard.sh` | PreToolUse: hard-block destructive commands |
| `hooks/git-activity.sh` | SessionStart + UserPromptSubmit: report outside-session git changes |

## Notes

- Hook commands resolve `${DEVIN_PROJECT_DIR:-$PWD}`; no absolute paths.
- branch-guard and git-guard resolve the target's own repo, so they cover child repos in sessions rooted here.
- git-activity snapshots this repo plus every child dir that is its own repo; reports tag child repos by name.
- Sessions rooted in a child repo need their own `.devin` to get these guards.
- PostToolUse and Stop run the impeccable design check when installed at `.agents/skills/impeccable`; skipped silently otherwise.
