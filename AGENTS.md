# Agent Guide

Copier template for new lab meta-repos.

## Project map

- `copier.yml`: field contract (slug, description)
- `template/`: scaffold rendered into generated labs

## Project boundaries

- Template conditionals belong in Jinja; never post-process generated labs to correct template output.
- The template ships generic machinery only: no index files, personal config, scheduled jobs, or secrets.
- `template/.github/workflows/` ships the caller stubs pointing at the org reusable-workflow hub; labs generated outside an org hosting the hub must re-point or replace the `uses:` refs.
