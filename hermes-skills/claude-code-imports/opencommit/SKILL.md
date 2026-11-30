---
name: opencommit
description: Commit (and optionally push) changes in a git project with an AI-generated Conventional Commit message via opencommit (`oco`). Use whenever the user says "opencommit", "oco", "commit", "commit and push", "push my changes", "commit with push", or finishes a chunk of work and wants it saved. Defaults to commit only, split into one commit per logical change (feature / fix / chore / docs / test …); pushes only when asked. Does nothing if no files changed.
argument-hint: "[push] [message...] [path...]"
---

# OpenCommit

Commit a git project with an AI-written message. Everything goes through
`scripts/opencommit.sh` (next to this file), which handles the no-change check,
staging, safety checks, `oco -y`, and push.

The user's request may carry modifiers (e.g. `push`, `one commit`, a message, or
paths); with none, use the default (split by logical change, commit only, no
push). Work in the current directory's repo. When done, report one line per
commit, plus anything the user must act on (e.g. a blocked safety check).

## Prerequisites (check once per machine)

- `git`, and `oco` on PATH (`npm i -g opencommit`).
- oco config in `~/.opencommit` (provisioned by the dotfiles) or the `OCO_*` env
  vars; the API key comes from `OCO_API_KEY` (kept in `~/.zsh_secrets`). Never
  print it.
- If `oco` is missing or unreachable the script exits 6: fall back to `-m`.

## Default: one commit per logical change

**Unless the user says otherwise, never lump unrelated changes into one commit.**
Each feature, bug fix, refactor, chore, docs update, or test-only change gets its
own commit so the history stays readable — even when only a few files changed.

Procedure (when no paths, no `-m`, and nothing pre-staged):

1. Inspect: `git status --short` and `git diff` (plus `git diff --stat`; read
   untracked files that matter).
2. Group files by *intent*, not by directory. Typical groups: `feat`, `fix`,
   `refactor`, `perf`, `chore` (deps, config, tooling, gitignore), `docs`, `ci`,
   `test` (only tests that are *not* part of a feature/fix above).
   - A feature's source + its tests + its config/docs belong in **one** commit.
   - Lockfile/dependency bumps go with the change that needs them, else `chore`.
   - Pure formatting/rename noise is its own commit.
   - Order commits so each one is coherent on its own (foundations first).
3. Run the script once per group, in order, passing that group's files:
   `opencommit.sh -c "<what this group is>" -- path1 path2 …`
   (use `-m "type: …"` if you already know the message or exit 6 happens).
4. If a **single file** mixes two intents, keep it whole in the dominant group
   (no hunk-level staging) and say so in the report.
5. Push (if requested) **once**, by adding `--push` to the **last** run only.
6. Report one line per commit (`hash subject`).

**Single commit instead** when: the user says "one commit"/"single commit"/
"squash"/"everything together", names specific files, gives `-m`, has already
staged something (commit exactly what is staged), or all changes are genuinely
one logical change (just run `opencommit.sh` once).

## Modes

| User says | Run |
|---|---|
| "opencommit", "oco", "commit", "just commit" (**default**) | split by logical change (see above), one `opencommit.sh -- <group files>` per commit |
| "commit and push", "with push", "opencommit push", "push" | same split, `--push` on the last commit only |
| "one commit", "single commit", "commit everything together" | `opencommit.sh` (stages all, one commit) |
| gives an explicit message ("commit with message …") | `opencommit.sh -m "…"` |
| wants to preview | `opencommit.sh --dry-run` |
| names specific files | `opencommit.sh -- path1 path2` |
| hints at intent ("this is a refactor of auth") | `opencommit.sh -c "refactor of auth"` |

"OpenOpenCommit" and other spellings are the same as "opencommit". If the user
does not mention push, **do not push**. Flags combine (`--push -c "…"`).

## How to run

```bash
bash "${HERMES_HOME:-$HOME/.hermes}/skills/claude-code-imports/opencommit/scripts/opencommit.sh" [flags] [-- paths]
```

Add `-C "<dir>"` when the repo is not the current directory. Run from the repo
the user is working in; if the working directory is not a repo, ask which one.

## What the script does (in order)

1. **No files changed → does nothing** and says so (exit 0). It only mentions
   unpushed commits; it never pushes in that case. Never create an empty commit.
2. **Stages**: given paths → those; something already staged → only that
   (unstaged files are left alone and reported); nothing staged → `git add -A`.
3. **Safety check** — blocks (exit 3) on `.env` / key / `.pem` files, strings
   that look like API keys or private keys, and files over 5 MiB. Auto-staged
   changes are unstaged again on a block. Tell the user what was flagged;
   use `--force` only if they confirm it is intentional.
4. **Commits** with `oco -y` (90 s timeout, `OCO_TIMEOUT` to change). Success is
   judged by HEAD moving, not exit codes.
5. **Pushes** (only with `--push`): plain `git push`, or `git push -u origin HEAD`
   when the branch has no upstream. Never force-pushes.

## Exit codes and what to do

| Code | Meaning | Action |
|---|---|---|
| 0 | committed / pushed, or nothing to do | Report the one-line result (`RESULT:` line + commit hash/subject). |
| 3 | safety check blocked | Show the flagged items; ask before `--force`. |
| 4 | commit failed (pre-commit hook) | Show the hook output, fix the cause, rerun. Never use `--no-verify` unless asked. |
| 5 | push failed | Report it. If non-fast-forward, suggest `git pull --rebase` and ask before doing it. Never force-push. |
| 6 | AI message unavailable (oco missing, endpoint unreachable, timeout) | Read `git diff --cached --stat` and the diff, write a Conventional Commit message (`feat|fix|refactor|docs|test|chore|perf|ci: description`, imperative, ≤72 chars), rerun with `-m "…"`. Changes are still staged. |

`oco` also crashes with `ERR_TTY_INIT_FAILED` when there is no TTY (agent/cron shells); the script
reports it as exit 6, so go straight to the `-m` path. Review `git status`/staged list first to
confirm secrets (`.env`, sessions, state files) are gitignored and not staged.

If `oco` fails with credits/endpoint errors, config is in `~/.opencommit`
(`OCO_API_URL` must include `/v1`). The key is a secret — never print it.

## Notes

- Some of the user's machines have a global hook that blocks a bare `git commit`
  in the shell tool. This skill is unaffected because `oco` and the script do
  the committing. Do not run `git commit` directly; use `-m` here instead.
- Repos with a `pre-push` hook (e.g. the dotfiles repos run a leak gate) may take
  a while or reject the push; report the hook output instead of bypassing it.
- Do not add "Co-Authored-By" or other attribution lines.
