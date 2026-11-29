# =============================================================================
# Common Zsh Configuration (cross-platform, OS-agnostic)
# Aliases & utilities sourced from ~/.zshrc's explicit module array.
# macOS-specific aliases are in ~/.zsh/os.zsh (chezmoi template).
# Secrets, PATH, and TERM fallback are handled in ~/.zshrc (load-order critical).
# =============================================================================

# Short-circuit for non-interactive shells (scp, rsync, git hooks, ssh cmd).
[[ -o interactive ]] || return 0

# --- Alias ---

# linux
alias ms="/config/.local/bin/moshi-hook serve"  # 启动 moshi-hook 服务(Linux/NAS)


# chezmoi
alias cz="chezmoi"  # chezmoi 简写
alias cza="chezmoi add"  # chezmoi 添加文件到源仓库
alias czd="chezmoi diff"  # chezmoi 查看改动差异
alias cze="chezmoi edit"  # chezmoi 编辑被管理的文件
alias czs="chezmoi status"  # chezmoi 查看状态
alias czu="chezmoi update"  # chezmoi 拉取更新并应用
alias czp="chezmoi git push"  # chezmoi 源仓库 git push
alias czr="chezmoi re-add"  # chezmoi 把本机改动回写源仓库(re-add)

# bitwarden: unlock and hand the session to Hermes (bwl = lock and clean up)
alias bwu='(umask 077; bw unlock --raw > ~/.hermes/cache/scratch/bw_session) && echo "bw unlocked for Hermes"'  # 解锁 Bitwarden 并把 session 交给 Hermes
alias bwl='bw lock; rm -f ~/.hermes/cache/scratch/bw_session'  # 锁定 Bitwarden 并清理 session

# aic2 wrapper
ac() {  # 运行 aic2 命令行
  command aic2 "$@"
}

# look: view images in the terminal via kitty's `kitten icat`
look() {  # 在终端显示图片(kitty icat)
  if ! command -v kitten &>/dev/null; then
    print -u2 "look: kitty is not available (kitten not found in PATH)"
    return 127
  fi
  kitten icat "$@"
}


# =============================================================================
# Standard Command Overrides
# =============================================================================

alias vi="nvim"  # 用 nvim 代替 vi
alias md="vim README.md"  # 编辑当前目录 README.md
alias x="clear"  # 清屏
alias c="claude"  # 启动 Claude Code
alias cls="clear"  # 清屏
alias type="type -a"  # 显示命令的所有定义位置(type -a)
alias where="which"  # 查找命令位置(等同 which)
alias grep='grep --color=auto'  # grep 带颜色
alias fgrep='fgrep --color=auto'  # fgrep 带颜色
alias egrep='egrep --color=auto'  # egrep 带颜色

# ============================================================
# Configuration Editing
# Uses chezmoi edit when available, falls back to vi on error
# ============================================================

_edit() {
  local file="$1" src
  local ov="${DOTFILES_OVERLAY_DIR:-$HOME/.local/share/dotfiles-private}"
  local ovstate="${XDG_STATE_HOME:-$HOME/.local/state}/chezmoi-overlay/chezmoistate.boltdb"
  if command -v chezmoi &>/dev/null; then
    # The private overlay (if any) owns secrets/personal files — try it first.
    if [[ -d "$ov/.git" ]]; then
      src="$(chezmoi source-path --source "$ov" --persistent-state "$ovstate" "$file" 2>/dev/null)"
      if [[ -n "$src" ]]; then
        chezmoi edit --apply --source "$ov" --persistent-state "$ovstate" "$file" || vi "$file"
        return
      fi
    fi
    # `chezmoi managed <unmanaged-path>` exits 0 with no output, so test source-path
    # (non-zero + "not managed" when the target has no source — e.g. a half-applied host).
    # create_ files are first-run placeholders (e.g. ~/.zsh_secrets): edit the deployed file,
    # never the placeholder in the public source tree.
    src="$(chezmoi source-path "$file" 2>/dev/null)"
    if [[ -n "$src" && "${src:t}" != create_* ]]; then
      chezmoi edit --apply "$file" || vi "$file"
      return
    fi
  fi
  vi "$file"
}

# ? : searchable cheat-sheet of every alias & function under ~/.zshrc and ~/.zsh/*.zsh
# (incl. the private personal.zsh), opened in $EDITOR. Shows ONLY "name  description" -
# the description is the trailing "  # ..." comment on the alias/function line, so EVERY new
# alias/function MUST end its definition line with one (missing ones show as "(no comment)").
# Generated on the fly: never stale, nothing private is committed. Inside vi: /keyword.
# Names starting with "_" are internal helpers and are skipped.
shortcuts() {  # 生成并打开快捷键速查表(? 的实现)
  local out="${TMPDIR:-/tmp}/shortcuts.txt" f full=0
  [[ $1 == full ]] && full=1   # `?!` passes "full": also show the command each alias expands to
  if (( full )); then
    print -r -- "# Shortcuts: name | command | description. Search with /keyword" > "$out"
  else
    print -r -- "# Shortcuts: name, then what it does. For the command use '?!' or 'which <name>'. Search with /keyword" > "$out"
  fi
  for f in ~/.zshrc ~/.zsh/*.zsh(N); do
    [[ -f $f ]] || continue
    awk -v full=$full -v file="${f/#$HOME/~}" '
      func emit(name, line, cmd,   d) {
        if (name ~ /^_/) return
        d = ""
        if (line ~ /[ \t]#[ \t]/) { d = line; sub(/^.*[ \t]#[ \t]*/, "", d) }
        if (d == "") d = "(no comment)"
        if (!n++) printf "\n===== %s =====\n", file
        if (full) printf "%-14s | %s | %s\n", name, cmd, d
        else printf "%-14s %s\n", name, d
      }
      /^[[:space:]]*alias[[:space:]]/ {
        l = $0; sub(/^[[:space:]]*alias[[:space:]]+(--[[:space:]]+)?/, "", l)
        name = l; sub(/=.*$/, "", name); gsub(/["\x27]/, "", name)
        if (seen[name]++) next
        c = l; sub(/^[^=]*=/, "", c); if (c ~ /[ \t]#[ \t]/) sub(/[ \t]+#[ \t].*$/, "", c)
        gsub(/^["\x27]|["\x27][ \t]*$/, "", c)
        emit(name, $0, c); next }
      /^[[:space:]]*function[[:space:]]+[A-Za-z_]/ {
        l = $0; sub(/^[[:space:]]*function[[:space:]]+/, "", l); sub(/[[:space:]]*(\(\))?[[:space:]]*\{.*$/, "", l)
        emit(l, $0, "(function)"); next }
      /^[[:space:]]*[A-Za-z_][A-Za-z0-9_-]*[[:space:]]*\(\)[[:space:]]*\{/ {
        l = $0; sub(/^[[:space:]]+/, "", l); sub(/[[:space:]]*\(\).*$/, "", l)
        emit(l, $0, "(function)"); next }
    ' "$f" >> "$out"
  done
  ${=EDITOR:-vi} "$out"
}
alias '?'="noglob shortcuts"   # 打开所有 alias/函数 的快捷键速查表(vi 中可搜索)
alias '?!'="noglob shortcuts full"   # 速查表详细版:快捷键 + 实际命令 + 说明(vi 中可搜索)

# --- Core Config Files ---
alias ez="_edit ~/.zshrc"  # 编辑 ~/.zshrc
alias etmux="_edit ~/.tmux.conf"  # 编辑 tmux 配置
alias evi="_edit ~/.config/nvim/init.lua"  # 编辑 Neovim 配置
alias eyy="_edit ~/.config/yazi/yazi.toml"  # 编辑 Yazi 配置
alias essh="_edit ~/.ssh/config"  # 编辑 SSH 配置
alias eh="_edit ~/.zsh_history"  # 编辑 zsh 历史记录
alias er="_edit ~/README.md"  # 编辑 dotfiles README
alias eb="chezmoi cd"  # 进入 chezmoi 源码目录

# ai config
alias ecc="_edit ~/.claude/settings.json"  # 编辑 Claude Code settings.json

# --- Zsh Modules ---
alias ea="_edit ~/.zsh/common.zsh"  # 编辑 common.zsh(通用 alias/函数)
alias egit="vi ~/.gitconfig.local"  # 编辑 ~/.gitconfig.local
alias ed="_edit ~/.zsh/docker.zsh"  # 编辑 docker.zsh
alias ek="_edit ~/.zsh/bindkey.zsh"  # 编辑 bindkey.zsh(键位绑定)
alias eai="_edit ~/.zsh/ai.zsh"  # 编辑 ai.zsh(AI 启动器)
alias eplatform="_edit ~/.zsh/platform.zsh"  # 编辑 platform.zsh(平台辅助函数)
alias ec="_edit ~/.zsh/common.zsh"  # 编辑 common.zsh(同 ea)
alias es="_edit ~/.zsh_secrets"  # 编辑共享加密 secrets(~/.zsh_secrets)
# esl = edit secret local: per-machine secrets, NOT managed/synced by chezmoi (plain 0600 file).
# Loaded right after ~/.zsh_secrets, so a value here overrides the shared one on this machine only.
esl() {  # 编辑本机专用 secrets(~/.zsh_secrets.local,不同步)
  local f="$HOME/.zsh_secrets.local"
  if [[ ! -e "$f" ]]; then
    ( umask 077; printf '%s\n' '# ~/.zsh_secrets.local - THIS machine only (not synced, not encrypted by chezmoi).' '# Same format as ~/.zsh_secrets: export NAME='"'"'value'"'"'. Overrides the shared file.' > "$f" )
  fi
  chmod 600 "$f" 2>/dev/null
  ${=EDITOR:-vi} "$f"   # ${=...} word-splits an EDITOR such as "code -w"
}

# --- Chezmoi Templates (chezmoi edit preferred, vi fallback) ---
alias eosi="_edit ~/.zsh/os.zsh"  # 编辑 os.zsh(系统相关配置)
alias ehost="_edit ~/.zsh/host.zsh"  # 编辑 host.zsh(主机相关配置)

# --- Source/Reload ---
alias r="source ~/.zshrc"  # 重新加载 ~/.zshrc
alias rt="tmux source ~/.tmux.conf"  # 重新加载 tmux 配置
alias senv="source .venv/bin/activate"  # 激活当前目录的 .venv 虚拟环境

# --- Navigation Shortcuts ---
alias ..="cd .."  # 上一级目录
alias cd..="cd .."  # 上一级目录
alias ...="cd ../.."  # 上两级目录
alias ....="cd ../../.."  # 上三级目录
alias .....="cd ../../../.."  # 上四级目录
alias ~="cd ~"  # 回到 home 目录
alias -- -="cd -"  # 回到上一个目录
alias dl="cd ~/Downloads"  # 进入 ~/Downloads


# =============================================================================
# File Operations & Navigation
# =============================================================================

alias rm="rm -i -v"  # 删除前确认并显示过程
alias mv="mv -v"  # 移动并显示过程
alias cp="cp -v"  # 复制并显示过程
alias chmox="chmod -x"  # 去掉文件可执行权限(chmod -x)
alias tree="eza --tree"  # 用 eza 显示目录树
alias treel="eza --tree --long"  # 用 eza 显示详细目录树

# Enhanced listing (eza)
if command -v eza >/dev/null 2>&1; then
  alias ls="eza --icons=auto"  # 列目录(eza 带图标)
  alias ll="eza --icons=auto -lh"  # 详细列表(含大小)
  alias la="eza --icons=auto -lah"  # 详细列表(含隐藏文件)
else
  alias ls="ls --color=auto"  # 列目录(eza 带图标)
  alias ll="ls -lh"  # 详细列表(含大小)
  alias la="ls -lah"  # 详细列表(含隐藏文件)
fi

# Yazi (File Manager)
function ya() {  # 打开 yazi 文件管理器,退出后 cd 到最后所在目录
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
	yazi "$@" --cwd-file="$tmp"
	if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
		cd -- "$cwd"
	fi
	rm -f -- "$tmp"
}

# Zoxide
if command -v zoxide >/dev/null 2>&1; then
  alias zz='cd "$(zoxide query -i)"'  # 用 zoxide 交互式选择并跳转目录
else
  alias zz='cd'  # 用 zoxide 交互式选择并跳转目录
fi


# =============================================================================
# SSH & Remote Connections (host aliases live in the private overlay: ~/.zsh/personal.zsh)
# =============================================================================


function pem() {  # 把 SSH 私钥转换/重新生成为 PEM 格式
    echo "Input ssh.key path to regenerate key file:"
    autoload -Uz compinit; compinit
    zmodload zsh/zle
    bindkey '^I' expand-or-complete
    vared -p 'ssh.key path: ' -c SSHKEY_PATH
    chmod 600 "$SSHKEY_PATH"
    ssh-keygen -f "$SSHKEY_PATH" -m PEM -p
}


# =============================================================================
# Network & Connectivity (cross-platform)
# =============================================================================

alias hosts="sudo vi /etc/hosts"  # 用 sudo 编辑 /etc/hosts
alias ip="dig +short myip.opendns.com @resolver1.opendns.com"  # 查询本机公网 IP
alias urlencode='python3 -c "import sys, urllib as ul; print(ul.quote_plus(sys.argv[1]));"'  # 对字符串做 URL 编码


# =============================================================================
# Development Tools
# =============================================================================

# # HTTP Methods (Perl lwp-request)
# for method in GET HEAD POST PUT DELETE TRACE OPTIONS; do
#     alias "${method}"="lwp-request -m '${method}'"
# done
#
# # PDF Utils
# alias mergepdf='gs -q -dNOPAUSE -dBATCH -sDEVICE=pdfwrite -sOutputFile=_merged.pdf'

# =============================================================================
# Interactive Utilities
# =============================================================================
unalias size 2>/dev/null
size() {  # 按大小排序显示目录下各项占用
    # Default to current directory if no path is provided
    local target_path="${1:-.}"

    # Check if the path exists to avoid errors
    if [ -e "$target_path" ]; then
        du -h -d 1 "$target_path" | sort -h
    else
        echo "Error: Path '$target_path' does not exist."
        return 1
    fi
}

# fsize with fzf and zoxide
function fsize() {  # 用 fzf 选择常用目录并查看各项占用
    local selected_path

    if command -v zoxide >/dev/null 2>&1; then
        selected_path=$(zoxide query -l | fzf --prompt="Select directory to check size: " --height=40% --layout=reverse --border)
    fi

    if [[ -z "$selected_path" ]]; then
        selected_path="."
    fi

    echo "Checking size for: $selected_path"
    du -h -d 1 "$selected_path" | sort -h
}

# Safe top function for btop
function top() {  # 优先使用 btop 代替 top
    if command -v btop >/dev/null 2>&1; then
        btop
    else
        command top "$@"
    fi
}


# =============================================================================
# Miscellaneous
# =============================================================================

alias week='date +%V'  # 显示当前是第几周
alias map="xargs -n1"  # 把输入的每个词作为参数逐个执行(xargs -n1)

function t() {  # tmux 会话选择器/创建器
    # No arguments: interactive session picker
    if [ $# -eq 0 ]; then
        local sessions
        sessions=$(tmux list-sessions -F "#{session_name}" 2>/dev/null)

        if [ -z "$sessions" ]; then
            echo "No active tmux sessions found."
            echo -n "Create a new session? [Y/n]: "
            read -r response
            if [[ ! "$response" =~ ^[Nn]$ ]]; then
                echo -n "Session name (leave blank for default): "
                read -r SESSION_NAME
                if [ -z "$SESSION_NAME" ]; then
                    tmux new-session
                else
                    tmux new-session -s "$SESSION_NAME"
                fi
            fi
            return 0
        fi

        local session_count
        session_count=$(echo "$sessions" | wc -l | tr -d ' ')

        # If only one session exists, attach to it directly
        if [ "$session_count" -eq 1 ]; then
            echo "Attaching to session: $sessions"
            tmux attach-session -t "$sessions"
            return 0
        fi

        # Multiple sessions: show numbered list
        echo "Active tmux sessions:"
        local i=1
        while IFS= read -r session; do
            echo "  [$i] $session"
            ((i++))
        done <<< "$sessions"

        echo -n "Select session [1-${session_count}] or enter name: "
        read -r input

        local target
        if [[ "$input" =~ ^[0-9]+$ ]] && [ "$input" -ge 1 ] && [ "$input" -le "$session_count" ]; then
            # Numeric input: pick by index
            target=$(echo "$sessions" | sed -n "${input}p")
        else
            # Non-numeric: treat as session name
            target="$input"
        fi

        if tmux has-session -t "$target" 2>/dev/null; then
            tmux attach-session -t "$target"
        else
            echo "Error: Session '$target' not found."
            return 1
        fi

    else
        # Pass all arguments directly to tmux (e.g. t new -s work)
        command tmux "$@"
    fi
}

# herdr session picker — mirrors t(): no-arg = pick/attach, args pass through
function h() {  # herdr 会话选择器(参数直接传给 herdr)
    # Not interactive or no herdr: pass through (e.g. `h --help`)
    if [ $# -gt 0 ]; then
        command herdr "$@"
        return $?
    fi

    local json
    json=$(command herdr session list --json 2>/dev/null)
    if [ -z "$json" ]; then
        echo "herdr not running or unavailable. Launching default session..."
        command herdr --session default
        return $?
    fi

    # Extract session names from JSON (no jq dependency)
    local sessions
    sessions=$(echo "$json" | sed -n 's/.*"name":"\([^"]*\)".*/\1/p')

    if [ -z "$sessions" ]; then
        echo "No herdr sessions found."
        echo -n "Create default session? [Y/n]: "
        read -r response
        if [[ ! "$response" =~ ^[Nn]$ ]]; then
            command herdr --session default
        fi
        return 0
    fi

    local session_count
    session_count=$(echo "$sessions" | wc -l | tr -d ' ')

    # Single session: attach directly
    if [ "$session_count" -eq 1 ]; then
        echo "Attaching to session: $sessions"
        command herdr session attach "$sessions"
        return $?
    fi

    # Multiple sessions: numbered list
    echo "Active herdr sessions:"
    local i=1
    while IFS= read -r session; do
        echo "  [$i] $session"
        ((i++))
    done <<< "$sessions"

    echo -n "Select session [1-${session_count}] or enter name: "
    read -r input

    local target
    if [[ "$input" =~ ^[0-9]+$ ]] && [ "$input" -ge 1 ] && [ "$input" -le "$session_count" ]; then
        target=$(echo "$sessions" | sed -n "${input}p")
    else
        target="$input"
    fi

    if [ -n "$target" ]; then
        command herdr session attach "$target"
    fi
}


# --- Basic Configuration ---
HYPHEN_INSENSITIVE="true"
ENABLE_CORRECTION="false"
COMPLETION_WAITING_DOTS="true"
DISABLE_UNTRACKED_FILES_DIRTY="true"
HIST_STAMPS="yyyy-mm-dd"

# Completion styling
zstyle ':omz:update' mode disable
zstyle ':omz:update' frequency 90
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# History
HISTFILE=$HOME/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt auto_cd
setopt APPEND_HISTORY
setopt EXTENDED_HISTORY
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_ALL_DUPS
setopt HIST_FIND_NO_DUPS
setopt HIST_REDUCE_BLANKS
setopt HIST_SAVE_NO_DUPS
setopt SHARE_HISTORY

# --- Exports (cross-platform) ---
# Locale: en_US.UTF-8 where the host really has it (always on macOS). Minimal Linux
# hosts/containers often don't generate it, and an unavailable LC_ALL (also forwarded by
# ssh from the client) makes every child bash print "setlocale: cannot change locale".
_dl_loc="en_US.UTF-8"
if [[ "$OSTYPE" == linux* ]]; then
    _dl_have="$(locale -a 2>/dev/null)"
    if print -r -- "$_dl_have" | grep -qix 'en_US\.utf-\?8'; then _dl_loc="en_US.UTF-8"
    elif print -r -- "$_dl_have" | grep -qix 'C\.utf-\?8'; then _dl_loc="C.UTF-8"
    else _dl_loc=""
    fi
    unset _dl_have
fi
if [[ -n "$_dl_loc" ]]; then
    export LANG="$_dl_loc" LC_ALL="$_dl_loc"
else
    unset LC_ALL
    export LANG=C
fi
unset _dl_loc
export YAZI_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}/yazi"
export YAZI_ZOXIDE_OPTS="--height=40% --layout=reverse --border=rounded --info=inline"
export FZF_DEFAULT_OPTS="--height=40% --layout=reverse --border=rounded --info=inline"
export FZF_DEFAULT_COMMAND="fd --type f --strip-cwd-prefix --hidden --follow --exclude .git"

# Preferred editor — honored by chezmoi (edit/edit-config), git, sudoedit,
# crontab, etc. The `vi` alias below is NOT inherited by subprocesses, so
# without this export chezmoi falls back to its built-in default (`vi`) and
# fails on hosts lacking a real vi binary. Guarded so a box without nvim
# keeps chezmoi's fallback rather than pointing at a missing binary.
# (Previously set only in os.zsh_darwin + host.zsh_code-server; moved here
# so Linux/default hosts get it too.)
if command -v nvim >/dev/null 2>&1; then
  export EDITOR="nvim"
  export VISUAL="nvim"
fi

# PATH is consolidated in ~/.zshrc (phase 6); per-OS extras stay in os.zsh.

typeset -g ZSH_HAS_TTY=0
if [[ -o interactive && -t 0 && -t 1 ]]; then
    ZSH_HAS_TTY=1
fi

# --- fzf key-bindings only (skip completion to avoid conflicting with fzf-tab) ---
# fzf --zsh outputs BOTH key-bindings (lines 1–199) and completion (200+).
# Completion rebinds Tab, clobbering fzf-tab. Source only the key-bindings portion.
# Fallback order:
#   1. fzf --zsh        (fzf >= 0.48, e.g. GitHub-releases install)
#   2. ~/.fzf/shell/… (git-clone install)
#   3. /usr/share/doc/fzf/examples/… (Ubuntu/Debian apt package)
#   4. /usr/share/fzf/…  (Arch/Fedora package paths)
typeset -g _fzf_init="" _fzf_end=$'\n### end: key-bindings.zsh ###'
(( ZSH_HAS_TTY )) && _fzf_init="$(command fzf --zsh 2>/dev/null)"
if [[ -n "$_fzf_init" ]]; then
    eval "${_fzf_init%%"$_fzf_end"*}" 2>/dev/null
elif (( ZSH_HAS_TTY )) && [[ -r "${HOME}/.fzf/shell/key-bindings.zsh" ]]; then
    source "${HOME}/.fzf/shell/key-bindings.zsh"
elif (( ZSH_HAS_TTY )) && [[ -r "/usr/share/doc/fzf/examples/key-bindings.zsh" ]]; then
    source "/usr/share/doc/fzf/examples/key-bindings.zsh"
elif (( ZSH_HAS_TTY )) && [[ -r "/usr/share/fzf/key-bindings.zsh" ]]; then
    source "/usr/share/fzf/key-bindings.zsh"
fi

# NOTE: TERM ghostty fallback and ~/.zsh_secrets are sourced in ~/.zshrc
# (phases 3 and 5) so they run before any consumer (ai.zsh, plugins, tools).

# --- thefuck (interactive shells only) ---
if [[ -z "${_THEFUCK_ALIAS_LOADED:-}" ]] && command -v thefuck >/dev/null 2>&1; then
    _thefuck_alias="$(thefuck --alias 2>/dev/null)" || _thefuck_alias=""
    if [[ -n "$_thefuck_alias" ]]; then
        eval "$_thefuck_alias"
        export _THEFUCK_ALIAS_LOADED=1
    fi
    unset _thefuck_alias
fi

# --- Zoxide init ---
# Eagerly initialize when available. The old lazy-load wrapper caused
# "defining function based on alias `z'" on shell reload: the first call to z
# triggers `zoxide init zsh` which sets `alias z=__zoxide_z`, then `source
# ~/.zshrc` tries to define z() again and zsh rejects redefining an alias as
# a function. Eager init is idempotent and takes < 1 ms.
if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi

# --- Reset terminal input modes ---
if (( ZSH_HAS_TTY )); then
    autoload -Uz add-zsh-hook
    _reset_terminal_input_modes() {
        [[ -t 1 ]] || return
        printf '\e[?1000l\e[?1002l\e[?1003l\e[?1006l\e[?1007l\e[?2004h'
    }
    add-zsh-hook precmd _reset_terminal_input_modes
fi

# --- Lazy load history search ---
if (( ZSH_HAS_TTY )); then
    autoload -Uz add-zsh-hook
    _load_history_search() {
        autoload -U up-line-or-beginning-search down-line-or-beginning-search
        zle -N up-line-or-beginning-search
        zle -N down-line-or-beginning-search
        add-zsh-hook -d precmd _load_history_search
    }
    add-zsh-hook precmd _load_history_search
fi

# --- Lazy load tmuxinator ---
function tmuxinator mux {  # 懒加载 tmuxinator
    unfunction tmuxinator mux
    [ -f "$HOME/.config/tmuxinator/tmuxinator.zsh" ] && source "$HOME/.config/tmuxinator/tmuxinator.zsh"
    $0 "$@"
}

# Custom cd function
cd() {  # 不带参数时用 zoxide 交互选择,否则正常 cd
  if [ $# -eq 0 ]; then
    zz
  else
    builtin cd "$@"
  fi
}

# Tmux auto-attach lives in ~/.zsh/tmux-auto.zsh (sourced last by ~/.zshrc).
# Set NO_AUTO_TMUX=1 to opt out.

# `moshi DIR` is provided by the moshi-hook Homebrew package as a symlink to
# moshi-hook. Do not define a shell helper here — it would shadow the packaged
# launcher in interactive zsh sessions.

export no_proxy="localhost,127.0.0.1,192.168.0.0/16,10.0.0.0/8,172.16.0.0/12,.local"   # gate:allow (generic RFC1918 ranges)
export NO_PROXY="localhost,127.0.0.1,192.168.0.0/16,10.0.0.0/8,172.16.0.0/12,.local"   # gate:allow (generic RFC1918 ranges)
