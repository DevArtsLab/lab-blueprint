# REPO_INDEX.md - lab-blueprint

> Single source of truth for what lives in this repository.
> Regenerate when files or folders are added, removed, or substantially rewritten.

## Top-level

| Path            | What it is                                         |
| --------------- | -------------------------------------------------- |
| `README.md`     | Entry point; usage                                 |
| `REPO_INDEX.md` | This index                                         |
| `AGENTS.md`     | Agent-facing conventions                           |
| `copier.yml`    | Copier contract: fields, defaults, slug validation |
| `LICENSE`       | MIT                                                |
| `SECURITY.md`   | Vulnerability reporting policy                     |
| `project.json`  | Repo slug and secret ids                           |
| `template/`     | Scaffold rendered into generated labs              |

## template/

| Path                            | What it is                                                                                             |
| ------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `.gitignore`                    | Meta-repo pattern: ignore all child dirs, whitelist tracked surfaces, `*.local.*` convention           |
| `AGENTS.md.jinja`               | Generated lab's agent guide (tracker field optional)                                                   |
| `README.md.jinja`               | Generated lab's README                                                                                 |
| `scripts/README.md`             | Automation dir convention                                                                              |
| `scripts/check-env/run.sh`      | Sweep: run each child repo's `scripts/check-env.sh`, flag repos missing the gate and orphaned env dirs |
| `.devin/`                       | Permissions config, hook wiring, three guard/reporter scripts                                          |
| `.github/workflows/auto-pr.yml` | Standalone auto-PR workflow                                                                            |
