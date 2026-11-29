#!/bin/zsh
# =============================================================================
# Platform helpers shared by OS/host alternates
# =============================================================================

typeset -g ZSH_PLATFORM_OS="$(uname -s 2>/dev/null || printf 'unknown')"
typeset -g ZSH_PLATFORM_HOST="${HOST:-$(hostname -s 2>/dev/null || hostname 2>/dev/null || printf 'unknown')}"

is_macos() {  # 判断是否 macOS
    [[ "${ZSH_PLATFORM_OS}" == "Darwin" ]]
}

is_linux() {  # 判断是否 Linux
    [[ "${ZSH_PLATFORM_OS}" == "Linux" ]]
}

is_nas_host() {  # 判断是否 NAS/code-server 主机
    [[ "${ZSH_PLATFORM_HOST}" == "code-server" || "${ZSH_PLATFORM_HOST}" == *nas* ]]
}

append_path_if_dir() {  # 目录存在才加入 PATH(去重)
    local _dir

    for _dir in "$@"; do
        if [[ -d "${_dir}" ]]; then
            path=("${_dir}" ${path:#"${_dir}"})
        fi
    done

    export PATH="${(j.:.)path}"
    unset _dir
}

first_command_path() {  # 返回第一个存在的命令路径
    local _cmd

    for _cmd in "$@"; do
        if command -v "${_cmd}" >/dev/null 2>&1; then
            command -v "${_cmd}"
            return 0
        fi
    done

    return 1
}

queue_post_zvm_hook() {  # 登记 vi-mode 初始化后要执行的钩子
    local _hook_name="$1"

    [[ -n "${_hook_name}" ]] || return 1

    if (( ${+parameters[_post_zvm_hooks]} )); then
        _post_zvm_hooks+=("${_hook_name}")
        return 0
    fi

    return 1
}

load_moshi_webhook_token() {  # 从 ~/.zsh_secrets 载入 moshi webhook 令牌
    [[ -n "${MOSHI_WEBHOOK_TOKEN:-}" ]] && return 0
    [[ -f "${HOME}/.zsh_secrets" ]] || return 1

    source "${HOME}/.zsh_secrets"
    [[ -f "${HOME}/.zsh_secrets.local" ]] && source "${HOME}/.zsh_secrets.local"
    [[ -n "${MOSHI_WEBHOOK_TOKEN:-}" ]]
}
