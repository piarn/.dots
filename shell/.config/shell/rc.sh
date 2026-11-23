# shellcheck shell=bash
# What bash and zsh share in an interactive shell. Kept fast: it starts no
# process, unless there's no ssh-agent yet. mise needs no hook, its shims (on
# PATH via environment.d) pick a project's mise.toml at each run.

# zoxide, by hand: `zoxide init` runs $(...) at startup and on every prompt.
# This starts a process only when the directory changes, or on z/zi. Each shell's
# rc file wires __z_hook into its own prompt.
if command -v zoxide >/dev/null 2>&1; then
    __z_pwd=$PWD
    __z_hook() {
        [ "$PWD" = "$__z_pwd" ] && return
        __z_pwd=$PWD
        zoxide add -- "$PWD"
    }
    z() {
        local dir
        if [ $# -eq 0 ]; then cd ~ || return
        elif [ "$1" = - ]; then cd - || return
        elif [ $# -eq 1 ] && [ -d "$1" ]; then cd -- "$1" || return
        else dir=$(zoxide query --exclude "$PWD" -- "$@") && cd -- "$dir" || return
        fi
    }
    zi() {
        local dir
        dir=$(zoxide query -i -- "$@") && cd -- "$dir" || return
    }
fi

# One ssh-agent per user, at a fixed socket, so every shell shares it and there's
# always one running. An agent already provided (forwarded over ssh, a desktop
# keyring, macOS) is used instead. A socket that exists is trusted without asking
# the agent (ssh-add would cost a process in every shell): if ssh ever says
# "Connection refused" for the agent, the agent died; rm "$SSH_AUTH_SOCK" and open
# a new shell.
__dots_ssh_agent() {
    [ -S "${SSH_AUTH_SOCK:-}" ] && return 0
    command -v ssh-agent >/dev/null 2>&1 || return 0
    export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR:-$HOME/.ssh}/ssh-agent.sock"
    [ -S "$SSH_AUTH_SOCK" ] && return 0
    rm -f "$SSH_AUTH_SOCK"
    ssh-agent -a "$SSH_AUTH_SOCK" >/dev/null
}
__dots_ssh_agent
unset -f __dots_ssh_agent

# fzf's Ctrl-R, Ctrl-T, Alt-C, from the pinned fzf: `dots link` writes the
# key-bindings part of `fzf --bash` / `fzf --zsh` to a file, so no process
# starts here.
# __dots_source_fzf <bash|zsh>
__dots_source_fzf() {
    local f="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/fzf.$1"
    if [ -r "$f" ]; then
        # shellcheck source=/dev/null
        . "$f"
        return 0
    fi
    # not generated yet: ask fzf itself, at the price of one process
    command -v fzf >/dev/null 2>&1 && eval "$(fzf "--$1" 2>/dev/null)"
    return 0
}

case ${OSTYPE:-} in
    darwin*) alias ls='ls -G' ;;
    *) alias ls='ls --color=auto' ;;
esac
alias grep='grep --color=auto'
alias v=nvim
alias update='dots upgrade'

# This machine only, never in the repo: what an installer wants to add to
# ~/.bashrc goes here instead, so the link stays.
# shellcheck source=/dev/null
if [ -r "$HOME/.config/shell/local.sh" ]; then . "$HOME/.config/shell/local.sh"; fi
