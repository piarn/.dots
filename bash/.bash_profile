# Login shells (a TTY, ssh): load the session environment once, start the
# desktop on tty1, otherwise carry on as an interactive shell.

# shellcheck source=.config/bash/env.sh
. "$HOME/.config/bash/env.sh"

# The desktop's own launch lives in ~/.rice once that exists; until then,
# tty1 starts sway as before.
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ "$(tty)" = /dev/tty1 ] && command -v sway >/dev/null 2>&1; then
    export XDG_CURRENT_DESKTOP=sway
    exec sway
fi

# shellcheck source=.bashrc
[ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"
