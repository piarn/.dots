# shellcheck shell=bash
# What bash and zsh share in an interactive shell. Kept fast: the one process it
# starts is ssh-add, to check the agent is alive. mise needs no hook, its shims
# (on PATH via environment.d) pick a project's mise.toml at each run.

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
# keyring, macOS) is left alone. ssh-add exits 2 only when it can't reach an agent.
__dots_ssh_agent() {
    command -v ssh-agent >/dev/null 2>&1 || return 0
    if [ -n "${SSH_AUTH_SOCK:-}" ]; then
        ssh-add -l >/dev/null 2>&1
        [ $? -eq 2 ] || return 0
    fi
    export SSH_AUTH_SOCK="${XDG_RUNTIME_DIR:-$HOME/.ssh}/ssh-agent.sock"
    ssh-add -l >/dev/null 2>&1
    [ $? -eq 2 ] || return 0
    rm -f "$SSH_AUTH_SOCK"
    ssh-agent -a "$SSH_AUTH_SOCK" >/dev/null
}
__dots_ssh_agent
unset -f __dots_ssh_agent

# fzf's Ctrl-R, Ctrl-T, Alt-C. Every distro files these somewhere else.
# __dots_source_fzf <bash|zsh>
__dots_source_fzf() {
    local f
    for f in \
        "/usr/share/fzf/key-bindings.$1" \
        "/usr/share/fzf/shell/key-bindings.$1" \
        "/usr/share/doc/fzf/examples/key-bindings.$1" \
        "/opt/homebrew/opt/fzf/shell/key-bindings.$1" \
        "/usr/local/opt/fzf/shell/key-bindings.$1"; do
        if [ -r "$f" ]; then
            . "$f"
            return 0
        fi
    done
    # a mise-installed fzf carries them inside the binary; this one call is the
    # price of not having a package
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
