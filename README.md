# lab-blueprint

Skeleton of a lab meta-repo: the parent folder that holds many independent child repos plus the agent machinery that governs them.

## What it ships

- `.gitignore` pattern: all top-level dirs ignored, named whitelists tracked, `*.local.*` convention for local-only files
- `.devin/`: permission deny list plus three session hooks (git-guard, branch-guard, git-activity)
- `.github/workflows/auto-pr.yml`: opens a PR on every non-default branch push
- `scripts/check-env/`: sweep that runs every child repo's env gate and flags orphaned env dirs
- `scripts/` and `AGENTS.md`: starter structure for lab automation and agent rules

## What it does not ship

No index files, no personal config, no scheduled jobs, no secrets. Those belong to the instance, not the template.

## Use it

```bash
copier copy path/to/lab-blueprint my-lab
cd my-lab && git init
```

Then create child repos inside it; the meta repo stays a thin catalog while each child tracks its own history.
