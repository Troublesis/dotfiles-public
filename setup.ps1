# =============================================================================
# Windows bootstrap wrapper — every question up front, then unattended.
#
# On a fresh PC:
#   winget install twpayne.chezmoi          # then open a NEW shell
#   chezmoi init Troublesis/dotfiles-public # clone over HTTPS (public repo, no login)
#   & "$(chezmoi source-path)\setup.ps1"    # this script
# (running this script directly also works: it clones if needed.)
#
# Secrets come from age-encrypted files (private overlay) when the age key exists; otherwise they are
# skipped and everything else still applies. Order:
#   1. execution policy + chezmoi            (no questions)
#   2. chezmoi init  -> clone + config questions: is_home, SSH sync, SSH key
#                       email, enable sshd         (all questions, no install yet)
#   3. (no key prompt; the age key is optional, see README)
#   4. chezmoi apply                         (fully unattended from here)
#
# Tip: run from an *Administrator* PowerShell to avoid the one UAC prompt the
# bootstrap otherwise raises when it enables sshd.
#
# Windows PowerShell 5.1 compatible (no `??`, no `?.`).
# =============================================================================
param([string]$Repo = 'Troublesis/dotfiles-public')

$ErrorActionPreference = 'Stop'
function Log-Info { param([string]$m) Write-Host "[INFO] $m" }
function Log-Ok   { param([string]$m) Write-Host "[OK]   $m" }
function Log-Warn { param([string]$m) Write-Warning $m }


# --- 1. Execution policy + chezmoi ------------------------------------------
if ((Get-ExecutionPolicy -Scope CurrentUser) -in 'Undefined', 'Restricted') {
    Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
    Log-Ok 'ExecutionPolicy (CurrentUser) = RemoteSigned'
}

function Update-SessionPath {
    $env:Path = (@([Environment]::GetEnvironmentVariable('Path', 'Machine'),
                   [Environment]::GetEnvironmentVariable('Path', 'User')) | Where-Object { $_ }) -join ';'
}

if (-not (Get-Command chezmoi -ErrorAction SilentlyContinue)) {
    Log-Info 'Installing chezmoi via winget'
    winget install --id twpayne.chezmoi --source winget --accept-package-agreements --accept-source-agreements
    Update-SessionPath
    if (-not (Get-Command chezmoi -ErrorAction SilentlyContinue)) {
        throw 'chezmoi not on PATH after install - open a new shell and re-run setup.ps1'
    }
}
Log-Ok "chezmoi $(chezmoi --version)"

# --- 2. chezmoi init: clone + ALL config questions (no install yet) -----------
# Re-running is safe: promptBoolOnce/promptStringOnce keep existing answers.
Log-Info 'chezmoi init (answer the config questions)'
chezmoi init $Repo
if ($LASTEXITCODE -ne 0) { throw "chezmoi init failed (exit $LASTEXITCODE)" }

# --- 2b. Secrets --------------------------------------------------------------
# Encrypted secrets need the age key at ~/.config/chezmoi/key.txt; without it they are skipped.
if (-not (Test-Path (Join-Path $HOME '.config/chezmoi/key.txt'))) {
    Log-Warn 'age key not found at ~/.config/chezmoi/key.txt - encrypted secrets will be skipped. See README: Secrets.'
}

# --- 3. chezmoi apply (no more questions) -----------------------------------
Log-Info 'chezmoi apply - unattended from here'
chezmoi apply
exit $LASTEXITCODE
