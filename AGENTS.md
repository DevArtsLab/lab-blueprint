# Agent Guide

Copier template for new lab meta-repos.

## Project map

- `copier.yml`: field contract (slug, description)
- `template/`: scaffold rendered into generated labs

## Project boundaries

- Template conditionals belong in Jinja; never post-process generated labs to correct template output.
- The template ships generic machinery only: no index files, personal config, scheduled jobs, or secrets.
- `template/.github/workflows/auto-pr.yml` is the standalone variant so generated labs work anywhere; labs inside an org that hosts a shared reusable workflow may swap it for the thin caller.
