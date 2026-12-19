# Securing a multi-agent system on Google Cloud

A hands-on codelab for **DevFest Kigali 2026** (Sat 19 Dec, 3:15 PM, Room A203): put Model Armor and Sensitive Data Protection in front of a four-agent ADK app, attack it yourself, then ship it to Cloud Run.

**Open the codelab: https://m-savadev.github.io/securing-multi-agent-codelab/**

It follows Google's [Securing a Multi-Agent System](https://codelabs.developers.google.com/codelabs/production-ready-ai-roadshow/3-securing-a-multi-agent-system/securing-a-multi-agent-system) codelab and uses its starter app, pinned to a tested commit, with:

- a `.env` that can't end up with an empty project ID
- a fast lane that creates all three templates (`make templates`)
- a direct test of the guard before any code (`make test-guard`)
- a catch-up for the coding step (`make catch-up`)
- an automatic six-attack red team, locally and live (`make redteam`)
- a deploy that checks APIs, the service account, roles and the image repository first

## Quick start (Cloud Shell)

```bash
git clone https://github.com/m-savadev/securing-multi-agent-codelab
cd ~/securing-multi-agent-codelab
make help
```

| Step | Command |
| --- | --- |
| Setup | `make setup` |
| APIs | `make apis` |
| Templates (or use the console) | `make templates` |
| Test the guard | `make test-guard` |
| Wire it in (or `make catch-up`) | edit `lab/app`, then `make check-code` |
| Run and attack | `make run`, then `make redteam` in a second tab |
| Ship | `make deploy`, then `make redteam URL=$(make url)` |
| Clean up | `make clean` |

## Layout

- `scripts/` step scripts; every one checks your sign-in and settings first
- `snippets/` the exact code the codelab adds, used by `make catch-up`
- `tools/` red team, catch-up and the site builder
- `codelab/codelab.md` the codelab source; `make site` renders it to `docs/` (GitHub Pages)
- `tests/` offline tests with a fake Model Armor, fake gcloud and a fake app; CI runs them on every push
- `lab/` (created by `make setup`, git-ignored) Google's starter app, where you work

The starter app is Google's, fetched from [h3xar0n/prai-roadshow-lab-3-starter](https://github.com/h3xar0n/prai-roadshow-lab-3-starter); `safety_util.py` comes from the [finished version](https://github.com/h3xar0n/prai-roadshow-lab-3-complete). This repository's own code is Apache 2.0.
