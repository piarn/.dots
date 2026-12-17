# Login shells (ssh, other ttys). tty1 never gets here: /etc/profile.d/zz-sway.sh
# replaces it with sway after sourcing ~/.config/env.
[ -r "$HOME/.config/env" ] && . "$HOME/.config/env"
[ -r "$HOME/.bashrc" ] && . "$HOME/.bashrc"
