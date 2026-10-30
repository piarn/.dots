# Interactive bash.
[[ $- == *i* ]] || return

# A terminal opened inside the desktop isn't a login shell, but inherits the
# environment from the one that started sway; anything else loads it here.
# shellcheck source=.config/bash/env.sh
[ "${DOTS_ENV:-}" = 1 ] || . "$HOME/.config/bash/env.sh"

HISTFILE="$HOME/.local/state/bash_history"
HISTSIZE=50000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize
[ -d "${HISTFILE%/*}" ] || mkdir -p "${HISTFILE%/*}"

# Kept fast: nothing here starts a process. mise needs no hook, its shims
# (on PATH via environment.d) pick a project's mise.toml at each run.

# fzf: Ctrl-R history, Ctrl-T files, Alt-C directories
[ -r /usr/share/fzf/key-bindings.bash ] && . /usr/share/fzf/key-bindings.bash

alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias v=nvim
alias update='sudo snapper -c root create -d "emerge @world" --command "emerge -avuDN @world"'
