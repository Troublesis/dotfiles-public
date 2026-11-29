# Rules for editing this repo (humans and AI agents)

## Secrets: age-encrypted, in the PRIVATE overlay only - the contract

Goal: `chezmoi apply` must succeed on EVERY machine, including ones without the age key, without network,
and without any password-manager CLI. Missing secrets are skipped; they never fail the apply.

1. **This public repo never contains a secret, an encrypted file or a key.** No `encrypted_*`, `*.age`, no values.
   Encrypted secrets live in the private overlay (see its CLAUDE.md). The leak gate (`tools/check-public.sh`) enforces it.
2. **Mechanism:** chezmoi's built-in age (`encryption = "age"`, `useBuiltin = true`, set in `.chezmoi.toml.tmpl`).
   Private key: `~/.config/chezmoi/key.txt` (chmod 600). The public recipient is derived from the key file's own
   comment line at `chezmoi init` time. The key is backed up in a password-manager secure note named `chezmoi/age-key`.
   **Run `chezmoi init` after restoring the key** so the recipient lands in the config.
3. **Two secrets files:** `~/.zsh_secrets` (shared, age-encrypted, synced) holds env vars every machine needs. `~/.zsh_secrets.local`
   (plain 0600, NEVER managed or synced by chezmoi; edit with `esl`) holds this machine's own secrets and overrides the shared file.
   Shells source both (shared first); Hermes reads both through `~/.local/bin/zsh-secrets-env` (`secrets.command` in `~/.hermes/config.yaml`).
   Never add `.zsh_secrets.local` to chezmoi or a template.
4. **Edit with `es`** (= `chezmoi edit --apply`): it decrypts, opens the editor, re-encrypts, and rewrites the live file.
   Editing `~/.zsh_secrets` in place does NOT update the encrypted copy (the next apply would revert it).
5. **Source file names (overlay):** `encrypted_private_dot_zsh_secrets.age` (always mirrors the repo);
   `create_encrypted_private_<name>.age` for files an app may rewrite or the user edits (git-credentials, tea config, ssh keys:
   written once, never overwritten). Add `private_`/`executable_` to match the target mode.
6. **Key-less machines:** every encrypted target must be listed in the overlay `.chezmoiignore` under the
   `not (stat ... key.txt)` guard. Without that line chezmoi aborts when it tries to decrypt.
7. **Public placeholders** (e.g. `create_private_dot_zsh_secrets.tmpl`) contain only commented `# export NAME=` lines.
8. **Adding a secret:** `es`, add `export NAME='value'`, save. Done (Hermes picks it up at its next start).
   To make a new file encrypted: `chezmoi add --encrypt --source <overlay> --persistent-state <overlay-state> <file>`, then
   add the target to the overlay's key-guard list.
9. **Verify before committing:** decrypt every `.age` into a scratch destination and compare sha256 + mode with the live
   files; render the overlay `.chezmoiignore` with and without `key.txt`; run `tools/check-public.sh --tree`.
10. Never commit rendered output, never print secret values in logs, and rotate anything that was ever committed in plain text.

## Shell aliases & functions: always carry a description comment

Every alias or function defined in `~/.zshrc` or `~/.zsh/*` (public sources here, and the private overlay's `personal.zsh` / `host.zsh_*`)
MUST end its definition line with a short trailing comment saying what it does: `alias gs="git status"  # 查看 git 状态` and
`myfunc() {  # 做什么`. The `?` command (`shortcuts()` in `dot_zsh/executable_common.zsh`) builds its cheat-sheet from exactly these comments
(name + description only); a missing one shows as `(no comment)`. Internal helpers named `_foo` are skipped. Keep aliases in the module
they belong to; do not put them elsewhere.
