#!/bin/zsh
# =============================================================================
# Terminal multiplexer helpers: t (tmux picker), h (herdr picker)
# Sourced from ~/.zshrc's module array (after common). Auto-attach lives in tmux-auto.zsh.
# =============================================================================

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
