---
name: uv-script-project-conventions
description: Use when writing a new script or project for the user.
---

# New script/project conventions (uv + Python)

## Where and how
- Default location: `<code root>/<project>`, where the code root is `~/code` unless this machine's notes (memory, AGENTS.md) name another root (some hosts, e.g. a NAS, use a different volume). Use the path the user gives if any. Always `uv` (`uv init`/`uv add`/`uv sync`/`uv run`), never pip/venv. Host system python may be old (3.8); set `requires-python` in pyproject and let uv fetch a newer one.
- src layout + `[project.scripts]` entry point + hatchling build; run with `uv run <entry>`.
- Secrets and tunables go in project-root `.env` (loaded with python-dotenv from the project root, not cwd). Ship `.env.example` with blank secrets; `chmod 600 .env`; gitignore `.env`, session/state files, logs, `.venv`.
- Never print secret values when verifying; mask with sed.

## Config design preferences
- Multi-account support is expected. Keep each account on ONE line: `NAME:id:secret,NAME2:id:secret` in a single env var; do not require a block of per-account variables. Keep the old per-variable form as a backward-compatible fallback. Validate entries and fail with a message naming the bad entry.
- Notifications go through Bark; make every Bark knob (level critical/timeSensitive/active/passive, volume, sound, archive, group, icon, call, id, encryption) configurable via `BARK_*` env and per-message.

## Reusable modules
- Split generic pieces (e.g. Bark client) into their own uv project (`<code root>/bark-py`), consumed via `[tool.uv.sources] x = { path = "../x", editable = true }`. Note to the user that clones need the sibling directory.
- If the `snippet-box` MCP is available, also store the module there (its tools may be deferred: search for them, describe, then call). Fields: title, code, language, description, docs, tags (tags as a JSON-array string worked). The snippet is a copy; tell the user it does not auto-sync.

## Scheduled delivery (cron / NAS task scheduler)
- Provide an executable `run.sh`: `set -euo pipefail`, `cd` to its own dir via `readlink -f`, extend PATH with `~/.local/bin`, fail clearly if `uv` is missing, append output to `logs/run.log`, pass args through (default subcommand `run`). The user schedules it (cron or the NAS task UI) and does the interval and any interactive first login.
- Exit codes distinguish failures (1 data/account error, 2 notification failure) so scheduler failure alerts work.
- Verify what is possible without credentials (`--help`, `--dry-run`, payload-building asserts) and say plainly what was not run.

## Publishing
- To publish, create the remote (the `gitea` skill if it is installed on this machine, otherwise ask which remote), then commit with the `opencommit` skill; commit the project (with `uv.lock`) and confirm secrets are not staged.
