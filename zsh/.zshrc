# Interactive zsh, matching .bashrc. bash remains the main shell here; this is so
# a Mac or a machine where zsh is the default still feels the same.
[ "${DOTS_ENV:-}" = 1 ] || . "$HOME/.config/shell/env.sh"

HISTFILE="$HOME/.local/state/zsh_history"
HISTSIZE=50000
SAVEHIST=100000
setopt hist_ignore_dups hist_ignore_space hist_erase_all_dups share_history
[ -d "${HISTFILE%/*}" ] || mkdir -p "${HISTFILE%/*}"

autoload -Uz compinit && compinit -d "$HOME/.cache/zcompdump"
bindkey -e
PROMPT='%n@%m %1~ %# '

. "$HOME/.config/shell/rc.sh"
__dots_source_fzf zsh
unset -f __dots_source_fzf
if typeset -f __z_hook >/dev/null; then
    autoload -Uz add-zsh-hook
    add-zsh-hook precmd __z_hook
fi
