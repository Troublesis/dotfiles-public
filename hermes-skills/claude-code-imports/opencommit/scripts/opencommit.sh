#!/usr/bin/env bash
# opencommit.sh — commit (and optionally push) a git project.
# Commit message comes from opencommit (`oco -y`) unless -m is given.
#
# Exit codes:
#   0 committed (and pushed if requested), or nothing to do
#   1 usage / unexpected error
#   2 not a git repo
#   3 blocked by safety check (secrets / large files / rebase in progress)
#   4 commit failed (hook failure, etc.)
#   5 push failed (or push impossible)
#   6 AI message unavailable (oco failed/timed out) -> rerun with -m "<message>"
set -u

OCO_TIMEOUT="${OCO_TIMEOUT:-90}"
MAX_FILE_BYTES="${OPENCOMMIT_MAX_FILE_BYTES:-5242880}" # 5 MiB

usage() {
  cat <<'EOF'
Usage: opencommit.sh [options] [-- <path>...]

  -p, --push           push after committing (default: commit only)
  -m, --message MSG    use MSG instead of an AI-generated message
  -c, --context TEXT   hint passed to oco for message generation
  -C, --repo DIR       operate on DIR instead of the current directory
  -n, --dry-run        show what would happen, change nothing
      --force          skip the secret / large-file safety check
  -h, --help           show this help

Staging: paths after `--` are staged; otherwise already-staged changes are
committed as-is; if nothing is staged, everything is staged (git add -A).
EOF
}

# Last N lines of $out with ANSI escapes and oco's spinner frames removed.
show_tail() {
  tr '\r' '\n' <"$out" | LC_ALL=C sed $'s/\033\\[[0-9;?]*[A-Za-z]//g' \
    | grep -v -e 'Generating the commit message' -e '^[[:space:]]*$' | tail -n "$1"
}

die() { echo "ERROR: $1" >&2; exit "${2:-1}"; }

push=0 dry=0 force=0 msg="" ctx="" repo="." paths=()
while (($#)); do
  case "$1" in
    -p|--push) push=1 ;;
    -m|--message) (($# >= 2)) || die "$1 needs a value"; msg="$2"; shift ;;
    -c|--context) (($# >= 2)) || die "$1 needs a value"; ctx="$2"; shift ;;
    -C|--repo) (($# >= 2)) || die "$1 needs a value"; repo="$2"; shift ;;
    -n|--dry-run) dry=1 ;;
    --force) force=1 ;;
    -h|--help) usage; exit 0 ;;
    --) shift; paths=("$@"); break ;;
    *) die "unknown option: $1 (see --help)" ;;
  esac
  shift
done

top="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || die "not a git repository: $repo" 2
cd "$top" || die "cannot cd to $top"
gitdir="$(git rev-parse --git-dir)"

if [[ -d "$gitdir/rebase-merge" || -d "$gitdir/rebase-apply" ]]; then
  die "rebase in progress — finish it (git rebase --continue/--abort) first" 3
fi

branch="$(git symbolic-ref --quiet --short HEAD || echo "(detached)")"
echo "repo:   $top"
echo "branch: $branch"

# --- 1. Anything to do? -----------------------------------------------------
if [[ -z "$(git status --porcelain -- "${paths[@]:-.}")" ]]; then
  echo "RESULT: nothing to commit — no files changed."
  upstream="$(git rev-parse --abbrev-ref '@{u}' 2>/dev/null || true)"
  if [[ -n "$upstream" ]]; then
    ahead="$(git rev-list --count "$upstream..HEAD" 2>/dev/null || echo 0)"
    ((ahead > 0)) && echo "note:   $ahead commit(s) not yet pushed to $upstream (nothing done)."
  fi
  exit 0
fi

# --- 2. Stage ---------------------------------------------------------------
auto_staged=0
if ((${#paths[@]})); then
  stage_cmd=(git add -- "${paths[@]}")
elif git diff --cached --quiet; then
  stage_cmd=(git add -A)
  auto_staged=1
else
  stage_cmd=()
fi

if ((dry)); then
  echo "DRY RUN — would run: ${stage_cmd[*]:-<nothing, using staged changes>}"
  git status --short -- "${paths[@]:-.}"
  echo "mode:   commit$( ((push)) && echo ' + push' ), message: $([[ -n $msg ]] && echo manual || echo AI)"
  exit 0
fi

((${#stage_cmd[@]})) && { "${stage_cmd[@]}" || die "staging failed"; }
git diff --cached --quiet && die "nothing staged after staging step (only ignored files changed?)" 0

unstage_if_auto() {
  ((auto_staged)) && { git reset -q 2>/dev/null || git rm -r -q --cached . 2>/dev/null; }
  return 0
}

# --- 3. Safety check (secrets, large files) ---------------------------------
if ((!force)); then
  problems=""
  while IFS= read -r -d '' f; do
    base="${f##*/}"
    case "$base" in
      .env.example|.env.sample|.env.template) ;;
      .env|.env.*|*.pem|*.key|*.p12|*.pfx|id_rsa|id_ed25519|id_ecdsa|id_dsa)
        problems+=$'\n'"  sensitive filename: $f" ;;
    esac
    size="$(git cat-file -s ":$f" 2>/dev/null || echo 0)"
    ((size > MAX_FILE_BYTES)) && problems+=$'\n'"  large file ($((size / 1048576)) MiB): $f"
  done < <(git diff --cached --name-only -z --diff-filter=ACMR)

  secret_re='AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{30,}|sk-[A-Za-z0-9_-]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY-----'
  hits="$(git diff --cached -U0 --no-color | grep -E '^\+[^+]' | grep -E -c "$secret_re" || true)"
  ((hits > 0)) && problems+=$'\n'"  $hits added line(s) look like API keys / private keys"

  if [[ -n "$problems" ]]; then
    unstage_if_auto
    echo "BLOCKED: safety check failed:$problems" >&2
    echo "Fix it (unstage / .gitignore / remove the secret), or rerun with --force if it is intentional." >&2
    exit 3
  fi
fi

echo "staged:"
git diff --cached --stat --no-color | sed 's/^/  /'
unstaged="$(git diff --name-only | wc -l | tr -d ' ')"
((unstaged > 0)) && echo "note:   $unstaged modified file(s) left unstaged."

# --- 4. Commit --------------------------------------------------------------
before="$(git rev-parse -q --verify HEAD 2>/dev/null || echo none)"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT

if [[ -n "$msg" ]]; then
  git commit -q -m "$msg" >"$out" 2>&1
else
  command -v oco >/dev/null 2>&1 || die "oco not installed (npm install -g opencommit) — rerun with -m" 6
  oco_args=(-y)
  [[ -n "$ctx" ]] && oco_args+=(-c "$ctx")
  oco "${oco_args[@]}" >"$out" 2>&1 </dev/null &
  oco_pid=$!
  bash -c 'sleep "$1"; kill "$2" 2>/dev/null' _ "$OCO_TIMEOUT" "$oco_pid" >/dev/null 2>&1 &
  watcher=$!
  disown "$watcher" 2>/dev/null # no "Terminated" job notice when we cancel it
  started=$SECONDS
  wait "$oco_pid" 2>/dev/null
  kill "$watcher" 2>/dev/null
  elapsed=$((SECONDS - started))
fi

# Judge success by HEAD movement, not exit codes.
after="$(git rev-parse -q --verify HEAD 2>/dev/null || echo none)"
if [[ "$before" == "$after" ]]; then
  echo "--- output ---" >&2
  show_tail 15 >&2
  if [[ -z "$msg" ]]; then
    reason="oco failed"
    ((elapsed >= OCO_TIMEOUT)) && reason="oco timed out after ${OCO_TIMEOUT}s"
    echo "RESULT: AI message unavailable ($reason). Changes are staged." >&2
    echo "Write a Conventional Commit message from the staged diff and rerun with -m \"type: description\"." >&2
    exit 6
  fi
  echo "RESULT: commit failed (pre-commit hook?). Changes remain staged." >&2
  exit 4
fi

echo "RESULT: committed"
git log -1 --format='  %h %s'

# --- 5. Push ----------------------------------------------------------------
((push)) || exit 0

[[ "$branch" == "(detached)" ]] && die "detached HEAD — not pushing" 5
export GIT_TERMINAL_PROMPT=0
if git rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1; then
  push_cmd=(git push)
else
  remote="$(git remote | grep -x origin || git remote | head -n 1)"
  [[ -n "$remote" ]] || die "committed, but no remote configured — cannot push" 5
  push_cmd=(git push -u "$remote" HEAD)
fi

if "${push_cmd[@]}" >"$out" 2>&1; then
  echo "RESULT: pushed to $(git rev-parse --abbrev-ref '@{u}' 2>/dev/null || echo remote)"
else
  show_tail 10 >&2
  echo "RESULT: committed locally, but push FAILED (rejected/auth/network). Not forcing." >&2
  echo "If rejected as non-fast-forward: git pull --rebase, then push again." >&2
  exit 5
fi
