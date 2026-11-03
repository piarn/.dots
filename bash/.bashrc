# Interactive bash.
[[ $- == *i* ]] || return

# A terminal opened inside a desktop isn't a login shell. It may have inherited
# the environment from the shell that started the desktop; anything else loads it.
# shellcheck source=/dev/null
[ "${DOTS_ENV:-}" = 1 ] || . "$HOME/.config/shell/env.sh"

HISTFILE="$HOME/.local/state/bash_history"
HISTSIZE=50000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize
[ -d "${HISTFILE%/*}" ] || mkdir -p "${HISTFILE%/*}"

# shellcheck source=/dev/null
. "$HOME/.config/shell/rc.sh"
__dots_source_fzf bash
unset -f __dots_source_fzf
if declare -F __z_hook >/dev/null; then
    PROMPT_COMMAND="__z_hook${PROMPT_COMMAND:+;$PROMPT_COMMAND}"
fi
