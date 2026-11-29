#!/bin/zsh
# =============================================================================
# Docker Aliases
# Shortcuts for Docker, Docker Compose, and container management
# =============================================================================

# --- Shortcuts ---
# --- Docker Shortcuts ---
alias d='docker'  # docker
alias dc='docker-compose'  # docker-compose
alias dup='docker-compose up -d'  # compose 后台启动服务
alias db='docker-compose up --build -d'  # compose 构建并后台启动
alias ddown='docker-compose down'  # compose 停止并删除容器/网络
alias dstop='docker-compose stop'  # compose 停止服务
alias dps='docker ps'  # 列出运行中的容器
alias dpsa='docker ps -a'  # 列出所有容器(含已停止)
alias dlogs='docker logs -f'  # 实时跟踪容器日志
alias dd='vi docker-compose.yml'  # 编辑当前目录 docker-compose.yml
alias dD='vi Dockerfile'  # 编辑当前目录 Dockerfile

# --- Monitoring ---
alias dmem="docker stats --no-stream --format \"table {{.ID}}\t{{.Name}}\t{{.MemUsage}}\t{{.MemPerc}}\" | sort -k 4 -rh"  # 按内存占用排序显示容器内存使用

# --- Functions ---
# enter the terminal in a running container with auto prompt with docker names with appropriate shell
function dsh() {  # fzf 选择运行中的容器并进入 shell
    local selected_container
    selected_container=$(docker ps --format "{{.Names}}" | fzf --prompt="Select container: " --height=40% --layout=reverse --border)

    if [[ -z "$selected_container" ]]; then
        echo "No container selected"
        return 1
    fi

    docker exec -it "$selected_container" /bin/sh
}