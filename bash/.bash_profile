# Login shells (a TTY, ssh): load the session environment once, let installed
# extras act on the login, otherwise carry on as an interactive shell.

# shellcheck source=/dev/null
. "$HOME/.config/shell/env.sh"

# ~/.rice puts its desktop launch here, so a terminal-only machine has none.
for __f in "$HOME"/.config/shell/profile.d/*.sh; do
    # shellcheck source=/dev/null
    [ -r "$__f" ] && . "$__f"
done
unset __f

# shellcheck source=.bashrc
[ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"
