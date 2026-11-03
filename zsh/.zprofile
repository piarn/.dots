# Login zsh (macOS opens every terminal this way): the same session environment
# and login extras as bash.
. "$HOME/.config/shell/env.sh"

() {
    setopt local_options null_glob
    local f
    for f in "$HOME"/.config/shell/profile.d/*.sh; do
        [ -r "$f" ] && . "$f"
    done
}
