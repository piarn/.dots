#!/usr/bin/env bash
# One-off: moves a machine from the first version of these dotfiles (~/.dots, and
# the ~/.rice that went with it) to this one. It keeps what was machine-local in
# the old repo, where the new layout expects it. Written for the ASUS; delete it
# once no machine has a ~/.dots.
#
#   migrate-from-dots.sh          show what it would do, change nothing
#   migrate-from-dots.sh --yes    do it (sudo is asked for by the old uninstaller)
#
# Afterwards: clone the new ~/.rice, run ~/.dotfiles/install.sh desktop, reboot.
set -euo pipefail

OLD=$HOME/.dots
OLD_RICE=$HOME/.rice
YES=0
case ${1:-} in
    --yes) YES=1 ;;
    '') ;;
    *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1 ;;
esac

step() { printf '==> %s\n' "$*"; }
run() {
    if [ "$YES" = 1 ]; then "$@"; else printf '    would run:'; printf ' %q' "$@"; echo; fi
}
tilde() { printf '%s' "${1/#"$HOME"/\~}"; }

[ -x "$OLD/install.sh" ] || { echo "no ~/.dots here, so nothing to migrate"; exit 0; }
[ "$YES" = 1 ] || echo "(dry run: nothing is changed; --yes does it)"

# The new ~/.rice has an install.sh, the old one didn't.
old_rice=0
[ -d "$OLD_RICE" ] && [ ! -e "$OLD_RICE/install.sh" ] && old_rice=1
repos=(.dots)
[ "$old_rice" = 0 ] || repos+=(.rice)

backup=$HOME/dots-before-migration-$(date +%Y%m%d-%H%M%S).tar.gz
step "back up ${repos[*]} (uncommitted work, no remote) to $(tilde "$backup")"
run tar -C "$HOME" -czf "$backup" "${repos[@]}"

# Read now: the old ~/.gitconfig and its identity include are links into ~/.dots.
# The new git config includes ~/.config/git/local for exactly these.
git_local=${XDG_CONFIG_HOME:-$HOME/.config}/git/local
step "git identity and signing into $(tilde "$git_local")"
for key in user.name user.email user.signingkey commit.gpgsign tag.gpgsign gpg.format gpg.ssh.allowedSignersFile; do
    value=$(git config --global --includes --get "$key" 2>/dev/null) || continue
    if [ -f "$git_local" ] && git config -f "$git_local" --get "$key" >/dev/null 2>&1; then
        echo "    $key: already set there, kept"
        continue
    fi
    echo "    $key = $value"
    [ "$YES" = 0 ] || git config -f "$git_local" "$key" "$value"
done

# Host entries the old repo's ssh config had, and config.local doesn't. The new
# repo's config only includes config.local.
ssh_config=$HOME/.ssh/config ssh_local=$HOME/.ssh/config.local
if [ -L "$ssh_config" ] && [[ $(readlink -f "$ssh_config") == "$OLD"/* ]]; then
    blocks=$(awk '
        NR == FNR { if ($1 == "Host") for (i = 2; i <= NF; i++) have[$i] = 1; next }
        $1 == "Host" { keep = 1; for (i = 2; i <= NF; i++) if ($i == "*" || ($i in have)) keep = 0 }
        $1 == "Include" || $1 == "Match" { keep = 0 }
        keep && !/^[[:space:]]*#/' "$([ -f "$ssh_local" ] && echo "$ssh_local" || echo /dev/null)" "$ssh_config")
    if [ -n "$blocks" ]; then
        step "ssh hosts from the old repo into $(tilde "$ssh_local"): $(awk '$1 == "Host" {printf "%s ", $2}' <<<"$blocks")"
        [ "$YES" = 0 ] || printf '\n# From ~/.dots/ssh/.ssh/config\n%s\n' "$blocks" >>"$ssh_local"
    fi
fi

# Files that are links into the old repos but are this machine's own. The
# uninstaller only unlinks them, so their contents are copied out first.
keep=("$HOME/.claude/CLAUDE.md" "$HOME/.config/git/allowed_signers")
stash=$HOME/.local/state/dots-migration
for f in "${keep[@]}"; do
    [ -L "$f" ] || continue
    target=$(readlink -f "$f")
    [[ $target == "$OLD"/* || $target == "$OLD_RICE"/* ]] || continue
    step "keep $(tilde "$f") as a file of its own"
    run mkdir -p "$stash"
    run cp "$target" "$stash/${f//\//%}"
done

# What the old install put outside the repos (its ledger), and its links. It
# also turns the display manager it replaced back on.
step "take the old setup out: ~/.dots/install.sh --uninstall"
previous_dm=$(cat /etc/greetd/dots/previous-dm 2>/dev/null || true)
if [ "$YES" = 1 ]; then "$OLD/install.sh" --uninstall --yes; else
    echo "    would run: ~/.dots/install.sh --uninstall --yes, which removes its links and"
    [ ! -s "$OLD/.extras-enabled" ] || echo "      turns off the extras: $(tr '\n' ' ' <"$OLD/.extras-enabled")"
    awk -F'\t' '
        $2 ~ /file$/ { n[$2]++; next }
        { names[$2] = names[$2] " " $3 }
        END {
            for (t in names) printf "      %s:%s\n", t, names[t]
            for (t in n) printf "      %s: %d files\n", t, n[t]
        }' "$HOME/.local/state/dots/ledger" 2>/dev/null | sort
fi

for f in "${keep[@]}"; do
    s="$stash/${f//\//%}"
    [ "$YES" = 1 ] && [ -f "$s" ] || continue
    if [ -e "$f" ] && ! cmp -s "$s" "$f"; then
        mv "$s" "$f.from-dots"
        echo "    $(tilde "$f") came back from an older backup; the ~/.dots copy is $(tilde "$f").from-dots"
    else
        mkdir -p "$(dirname "$f")"
        mv "$s" "$f"
    fi
done
[ "$YES" = 0 ] || rmdir "$stash" 2>/dev/null || true

# sway starts from the tty1 login (~/.rice's sway-session). A display manager's
# Sway entry runs plain sway, which fails on NVIDIA.
step "log in on tty1 instead of a display manager"
for dm in $(printf '%s\n' "${previous_dm%.service}" gdm sddm lightdm | awk 'NF && !seen[$0]++'); do
    if [ "$YES" = 1 ]; then
        ! systemctl is-enabled --quiet "$dm.service" 2>/dev/null || sudo systemctl disable "$dm.service"
    elif [ "$dm" = "${previous_dm%.service}" ] || systemctl is-enabled --quiet "$dm.service" 2>/dev/null; then
        echo "    would run: sudo systemctl disable $dm.service"
    fi
done

step "delete ${repos[*]} (they're in the backup) and links left pointing into them"
for r in "${repos[@]}"; do run rm -rf "${HOME:?}/$r"; done
if [ "$YES" = 1 ]; then
    find "$HOME" -maxdepth 6 -xtype l \( -lname '*.dots/*' -o -lname '*.rice/*' \) -print -delete 2>/dev/null \
        | sed "s|^$HOME|    removed ~|"
fi

echo
echo "Next:"
echo "  git clone <rice> ~/.rice"
echo "  ~/.dotfiles/install.sh desktop --with net,debug,containers,media"
echo "  reboot, then log in on tty1"
if [ -n "$previous_dm" ] || rpm -q greetd >/dev/null 2>&1; then
    echo "  after the reboot: sudo dnf remove greetd greetd-selinux (it ran this session, so it stays until then)"
fi
