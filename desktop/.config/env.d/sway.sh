# The sway desktop (portals pick their backend from this). POSIX sh.
export XDG_CURRENT_DESKTOP=sway
# What the desktop opens (sway keys, xdg-open, menus). Set your own in an earlier
# env.d file or the session's environment; these are only the defaults.
: "${TERMINAL:=foot}"
command -v librewolf >/dev/null 2>&1 && : "${BROWSER:=librewolf}"
: "${BROWSER:=firefox}"
export TERMINAL BROWSER
