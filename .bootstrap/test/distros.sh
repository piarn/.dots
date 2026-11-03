#!/usr/bin/env bash
# Runs the real installer in throwaway containers, as an ordinary user, to prove
# the package manifests and the sudo and no-sudo paths work on each distro.
# Needs podman. Changes nothing on this machine; the repos are mounted read-only.
#
#   .bootstrap/test/distros.sh                   the terminal profile on every distro
#   .bootstrap/test/distros.sh ubuntu:24.04      one image
#   MODE=no-sudo .bootstrap/test/distros.sh      as a user with no sudo at all
#   MODE=names .bootstrap/test/distros.sh        only check that package names exist
#   MODE=desktop .bootstrap/test/distros.sh      terminal + ~/.rice (packages and links)
#   MODE=desktop-run .bootstrap/test/distros.sh  desktop, then run your quickshell config
#                                                under a headless sway
#   MODE=full .bootstrap/test/distros.sh         terminal with toolchains and nvim setup
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
RICE="${RICE_DIR:-$HOME/.rice}"
MODE=${MODE:-sudo}
IMAGES=("$@")
if [ ${#IMAGES[@]} -eq 0 ]; then
    IMAGES=(debian:12 debian:13 ubuntu:24.04 ubuntu:26.04 fedora:latest archlinux:latest opensuse/tumbleweed:latest)
fi

# Enough of a machine to bootstrap: a user, sudo, and what install.sh needs first.
SETUP='
set -e
if command -v apt-get >/dev/null; then apt-get update -qq >/dev/null; apt-get install -y -qq --no-install-recommends bash curl ca-certificates sudo tar gzip xz-utils >/dev/null
elif command -v dnf >/dev/null; then dnf install -y -q bash curl sudo tar gzip findutils which util-linux >/dev/null
elif command -v pacman >/dev/null; then pacman -Sy --noconfirm --needed --quiet bash curl sudo tar gzip >/dev/null
elif command -v zypper >/dev/null; then zypper -q --non-interactive install --force-resolution bash curl sudo tar gzip findutils gawk >/dev/null # the image has busybox-gawk, a real system has gawk
fi
useradd -m tester
echo "tester ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/tester
cp -r /repos/dotfiles /home/tester/.dotfiles; cp -r /repos/rice /home/tester/.rice
command -v zsh >/dev/null || { (apt-get install -y -qq zsh || dnf install -y -q zsh || pacman -S --noconfirm --quiet zsh || zypper -q --non-interactive install zsh) >/dev/null 2>&1 || true; }
chown -R tester /home/tester
'
# The package names exist, without installing any: each manager's own query.
NAMES='
cd /repos/dotfiles/.bootstrap
for f in /repos/dotfiles/.bootstrap/packages.tsv /repos/rice/packages.tsv; do
  # columns: group tool gentoo apt dnf pacman zypper brew
  if command -v pacman >/dev/null; then c=6; pacman -Sy --noconfirm --quiet >/dev/null; q="pacman -Si"
  elif command -v apt-get >/dev/null; then c=4; apt-get update -qq >/dev/null; q="apt-cache show"
  elif command -v dnf >/dev/null; then c=5; q="dnf -q info"
  else c=7; zypper -q refresh >/dev/null; q="zypper -q info"; fi
  # a|b: whichever of them exists
  grep -v "^#" "$f" | cut -f"$c" | tr "," "\n" | grep -v "^-$" | grep . | sort -u | while read -r alts; do
    found=0
    for p in $(printf "%s" "$alts" | tr "|" " "); do
      out=$($q "$p" 2>/dev/null) || out=
      if [ -n "$out" ] && ! printf "%s" "$out" | grep -qi "not found"; then found=1; break; fi
    done
    [ "$found" = 1 ] || echo "  MISSING $alts"
  done
done
'
run_user() { su - tester -c "$1"; }

for image in "${IMAGES[@]}"; do
    echo "======== $image ($MODE)"
    case $MODE in
        names) inner="$NAMES" ;;
        desktop) inner="$SETUP"'
su - tester -c "DOTS_SKIP_NVIM=1 ./.dotfiles/install.sh desktop --no-toolchains" 2>&1 | grep -vE "^mise |^  " | tail -25
su - tester -c "bash -lc \"command -v sway foot quickshell swaylock wl-copy imv; ~/.local/bin/dots-polkit-agent --check && echo polkit-ok; cat ~/.config/xdg-desktop-portal/sway-portals.conf\"" 2>&1 | tail -14
' ;;
        desktop-run) inner="$SETUP"'
su - tester -c "DOTS_SKIP_NVIM=1 ./.dotfiles/install.sh desktop --no-toolchains" > /tmp/install.log 2>&1
[ -x /home/tester/.local/opt/quickshell/bin/quickshell ] || { echo "--- install log"; grep -nE "rror|fail|Problem|exit" /tmp/install.log | tail -8; grep -B12 "didn.t build" /tmp/install.log | cut -c1-170; }
cat /tmp/install.log | grep -E "^==> (compiling|downloading|this distro)|^Quickshell|^error|^warning: (quickshell|not installed)|^CMake Error|No match|not found in package|No provider" | tail -20
cat > /tmp/run-shell.sh <<"RUN"
export XDG_RUNTIME_DIR=/tmp/xrd WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 QT_QUICK_BACKEND=software
mkdir -p $XDG_RUNTIME_DIR; chmod 700 $XDG_RUNTIME_DIR
. ~/.config/shell/env.sh
printf "exec env QML2_IMPORT_PATH=\$HOME/.config/quickshell/theme quickshell -n > /tmp/qs.log 2>&1\n" > /tmp/sway.cfg
timeout 25 sway -c /tmp/sway.cfg >/tmp/sway.log 2>&1
command -v quickshell; quickshell --version
echo --- quickshell log; grep -vE "^\s*$" /tmp/qs.log | cut -c1-150 | grep -iE "Configuration Loaded|not installed|not found|failed to load|Cannot|error" | head -12
grep -q "Configuration Loaded" /tmp/qs.log && echo CONFIG-LOADED || { echo CONFIG-NOT-LOADED; tail -5 /tmp/sway.log | cut -c1-150; tail -15 /tmp/qs.log | cut -c1-150; }
RUN
su - tester -c "bash /tmp/run-shell.sh" 2>&1 | tail -28
' ;;
        full) inner="$SETUP"'
su - tester -c "./.dotfiles/install.sh terminal" 2>&1 | grep -vE "^mise |^  " | tail -12
su - tester -c "bash -lc \"./.dotfiles/install.sh --doctor; for f in ~/.local/share/nvim/mason/packages/*/mason-receipt.json; do jq -r .source.id \\\$f; done; sesh --version; cd ~/.config/nvim && nvim --headless +checkhealth\\ vim.lsp +qa 2>&1 | tail -2\"" 2>&1 | tail -38
' ;;
        no-sudo) inner="$SETUP"'
rm -f /etc/sudoers.d/tester
if command -v apt-get >/dev/null; then apt-get remove -y -qq sudo >/dev/null 2>&1 || true; fi
su - tester -c "DOTS_SKIP_NVIM=1 ./.dotfiles/install.sh terminal --no-sudo --no-toolchains" 2>&1 | grep -vE "^mise |^  " | tail -25
su - tester -c "bash -lc \"./.dotfiles/install.sh --doctor; echo --- versions; nvim --version | head -1; tmux -V; yazi --version | sed -n 2p; rg --version | head -1; command -v nvim; tmux -f ~/.config/tmux/tmux.conf new-session -d -s t 2>&1 && tmux list-sessions && tmux show -gqv @dots-loaded; tmux kill-server\"" 2>&1 | tail -30
if command -v zsh >/dev/null; then su - tester -c "zsh -lic \"echo zsh-ok \\\$DOTS_ENV; command -v nvim\"" 2>&1 | tail -2; fi
' ;;
        *) inner="$SETUP"'
su - tester -c "DOTS_SKIP_NVIM=1 ./.dotfiles/install.sh terminal --no-toolchains" 2>&1 | grep -vE "^mise |^  " | tail -25
su - tester -c "bash -lc \"./.dotfiles/install.sh --doctor; echo --- versions; nvim --version | head -1; tmux -V; yazi --version | sed -n 2p; rg --version | head -1; command -v nvim; tmux -f ~/.config/tmux/tmux.conf new-session -d -s t 2>&1 && tmux list-sessions && tmux show -gqv @dots-loaded; tmux kill-server\"" 2>&1 | tail -30
if command -v zsh >/dev/null; then su - tester -c "zsh -lic \"echo zsh-ok \\\$DOTS_ENV; command -v nvim\"" 2>&1 | tail -2; fi
' ;;
    esac
    podman run --rm --cap-add=SYS_NICE -v "$ROOT:/repos/dotfiles:ro,Z" -v "$RICE:/repos/rice:ro,Z" "docker.io/$image" bash -c "$inner"
    echo "exit: $?"
done
