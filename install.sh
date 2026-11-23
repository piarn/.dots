#!/usr/bin/env bash
# Puts this repo onto a machine: any Linux, macOS or WSL. Safe to re-run: every
# step only does what's missing.
#
#   ./install.sh [terminal]    shell, git, tmux, nvim and tools; any desktop, any terminal
#   ./install.sh desktop       terminal + the sway desktop from ~/.rice (Linux only)
#
#   --with net,debug,...       optional groups: net debug containers media (remembered)
#   --no-sudo                  nothing system-wide: tools come from mise, into ~/.langs
#   --no-toolchains            skip node, go, python and friends (langs/.config/mise)
#   --dry-run                  show the plan, change nothing
#
#   ./install.sh --link        links + pinned tools: no sudo, no system packages
#   ./install.sh --doctor      read-only health check, exits 1 on a failure
#   ./install.sh --outdated    pinned release tools vs. their latest upstream tag
set -euo pipefail

if [ "$(id -u)" -eq 0 ] && [ "${DOTS_ALLOW_ROOT:-0}" != 1 ]; then
    echo "error: run install.sh as yourself, not with sudo; it asks for sudo where it needs it" >&2
    exit 1
fi

DOTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=.bootstrap/lib.sh
. "$DOTS_DIR/.bootstrap/lib.sh"

# Top-level directories linked into $HOME (see .bootstrap/lib.sh, "links").
PACKAGES=(shell bash zsh env git ssh langs theme nvim scripts tmux)

MANIFEST="$BOOTSTRAP_DIR/packages.tsv"

# Remembered per machine, so a plain re-run keeps its profile and groups.
CONF_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/dots/install.conf"
PROFILE=''
WITH=''
NO_TOOLCHAINS=0
NO_SUDO=0
DRY_RUN=0
# shellcheck source=/dev/null
[ -r "$CONF_FILE" ] && . "$CONF_FILE"

# name|github repo|tag|asset ({tag} {os} {arch} filled in)|binaries|sha256 per os-arch
# The hashes are the release's SHASUMS256.txt, checked before anything runs;
# a new tag needs its new hashes.
RELEASES=(
    "mise|jdx/mise|v2026.10.23|mise-{tag}-{os}-{arch}.tar.gz|mise|linux-x64=4be3403954d8e8cdeba93bddd10212ae8ecb69ce549833041805a027b803d996,linux-arm64=4ae04207468000b50eb457610de80a0779b119ef32684e7489770934d36f9ad9,macos-x64=38f56451213155378580a205ffb39ffd516e1ae60a748631a000ada7cc0a9e49,macos-arm64=b9146f565a02c18dc117e63a9e59ec1cb5189d1602e2cc68b27c0322c2a5908d"
)

# --------------------------------------------------------------- steps

preflight() {
    local problems=() bin
    say "preflight (read-only): $(platform_name), packages via $PM"
    for bin in curl tar; do
        command -v "$bin" >/dev/null 2>&1 || problems+=("'$bin' not on PATH")
    done
    case $PM in none | brew) ;; *) [ "$(id -u)" -eq 0 ] || command -v sudo >/dev/null 2>&1 || problems+=("'sudo' not on PATH (try --no-sudo)") ;; esac
    curl -fsS --head --max-time 10 https://github.com >/dev/null 2>&1 \
        || problems+=("can't reach https://github.com")
    if [ ${#problems[@]} -gt 0 ]; then
        printf 'error: preflight failed, nothing was changed:\n' >&2
        printf '  - %s\n' "${problems[@]}" >&2
        exit 1
    fi
    [ "$PM" != none ] || warn "no system package manager in use: tools come from mise, and anything mise lacks is skipped"
}

# core and tools are the terminal; --with adds to them.
terminal_groups() {
    local extra=''
    [ "$PM" != portage ] || extra=gentoo
    echo "core tools $extra ${WITH//,/ }"
}

install_system_packages() {
    # shellcheck disable=SC2046
    install_manifest "$MANIFEST" dotfiles $(terminal_groups)
    install_clipboard_tool
    # macOS ships bash 3.2, too old for the tmux helper scripts
    if [ "$PM" = brew ] && ! brew list --versions bash >/dev/null 2>&1; then brew install bash; fi
}

# Which clipboard tool depends on the session, so it isn't in the manifest.
install_clipboard_tool() {
    [ "$PLATFORM" = linux ] && [ "$IS_WSL" = 0 ] && [ "$PM" != none ] && [ "$PM" != portage ] || return 0
    local tool pkg
    case ${XDG_SESSION_TYPE:-${WAYLAND_DISPLAY:+wayland}} in
        wayland) tool=wl-copy pkg=wl-clipboard ;;
        x11) tool=xclip pkg=xclip ;;
        *) return 0 ;;
    esac
    command -v "$tool" >/dev/null 2>&1 || pm_install "$pkg"
}

# Everything mise can supply, at the exact versions in langs/.config/mise/conf.d,
# so every machine runs the same tools whatever its distro ships. To move one
# forward: change its version there and run `dots link`.
PINS_FILE="$DOTS_DIR/langs/.config/mise/conf.d/tools.toml"

# The commands those tools provide. They're linked straight into ~/.local/bin,
# because going through mise's shim adds a process to every start of nvim or rg.
PINNED_COMMANDS=(nvim tmux fzf rg fd jq yq yazi ya zoxide btop bat ouch dust)

install_pinned_tools() {
    command -v mise >/dev/null 2>&1 || { warn "mise isn't installed; skipping the pinned tools"; return 0; }
    local tools cmd path
    tools=$(sed -n 's/^"\{0,1\}\([^" =]*\)"\{0,1\} *=.*/\1/p' "$PINS_FILE")
    say "pinned tools (mise, into ~/.langs/mise)"
    # shellcheck disable=SC2086
    mise install --yes $tools || warn "mise couldn't install all of them"
    mkdir -p "$LOCAL_BIN"
    for cmd in "${PINNED_COMMANDS[@]}"; do
        if path=$(mise which "$cmd" 2>/dev/null) && [ -n "$path" ]; then
            [ "$(readlink "$LOCAL_BIN/$cmd" 2>/dev/null)" = "$path" ] || ln -sf "$path" "$LOCAL_BIN/$cmd"
        else
            warn "mise has no '$cmd'"
        fi
    done
    hash -r 2>/dev/null || true
    write_fzf_bindings
}

# fzf's shell key bindings, from the pinned fzf itself so they match its version.
# Shells source these files (shell/.config/shell/rc.sh) instead of running fzf.
# Only the key-bindings part of `fzf --bash`: its `**` completion part loops over
# dozens of commands and starts grep, ~10 ms on every shell start.
write_fzf_bindings() {
    [ -x "$LOCAL_BIN/fzf" ] || return 0
    local sh
    mkdir -p "$STATE_DIR"
    for sh in bash zsh; do
        if "$LOCAL_BIN/fzf" "--$sh" >"$STATE_DIR/fzf.$sh.tmp" 2>/dev/null; then
            sed "/^### end: key-bindings/q" "$STATE_DIR/fzf.$sh.tmp" >"$STATE_DIR/fzf.$sh"
            rm -f "$STATE_DIR/fzf.$sh.tmp"
        else
            rm -f "$STATE_DIR/fzf.$sh.tmp"
            warn "fzf --$sh failed; shells will ask fzf at each start"
        fi
    done
}

# Before linking. A config that's already here holds this machine's hosts, so it
# becomes config.local instead of a backup nothing reads. config.local is never
# touched after that.
setup_ssh() {
    mkdir -p "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"
    local config="$HOME/.ssh/config" local_config="$HOME/.ssh/config.local"
    if [ -f "$config" ] && [ ! -L "$config" ] && [ ! -e "$local_config" ]; then
        mv "$config" "$local_config"
        echo "    moved your ~/.ssh/config to ~/.ssh/config.local"
    fi
    if [ ! -e "$local_config" ]; then
        printf '# This machine only, never in a repo. Read before ~/.dotfiles/ssh/.ssh/config.\n' >"$local_config"
    fi
    chmod 600 "$local_config"
}

save_conf() {
    mkdir -p "$(dirname "$CONF_FILE")"
    cat >"$CONF_FILE" <<EOF
# Written by ~/.dotfiles/install.sh: what this machine gets on a plain re-run.
PROFILE=${PROFILE:-terminal}
WITH=$WITH
NO_TOOLCHAINS=$NO_TOOLCHAINS
NO_SUDO=$NO_SUDO
EOF
}

install_releases() {
    local spec
    for spec in "${RELEASES[@]}"; do install_release "$spec"; done
}

# The user manager reads ~/.config/environment.d at start; tell it about
# new files without a re-login.
reload_user_manager() {
    systemctl --user daemon-reload 2>/dev/null || true
}

# Load ~/.config/environment.d the way a login shell does, for the steps
# below (this script may run from a shell started before the links existed).
load_env() {
    # shellcheck source=shell/.config/shell/env.sh
    . "$DOTS_DIR/shell/.config/shell/env.sh"
}

# mise's global toolchains (langs/.config/mise/config.toml) into ~/.langs/mise.
install_toolchains() {
    [ "$NO_TOOLCHAINS" = 0 ] || return 0
    command -v mise >/dev/null 2>&1 || return 0
    mkdir -p "$HOME/.langs"
    say "toolchains (mise install, into ~/.langs/mise)"
    mise install --yes || warn "mise install failed; run it again later"
}

# The plugins in tmux/plugins.lock, into ~/.config/tmux/plugins, each at its
# commit. tmux.conf calls their scripts itself; there's no plugin manager.
# A clone the lock no longer lists is removed. The local plugins (tmux-layers,
# tmux-sessionizer) are linked files with no .git, so they're never touched.
install_tmux_plugins() {
    command -v git >/dev/null 2>&1 || { warn "git isn't installed; skipping tmux plugins"; return 0; }
    local dir="$HOME/.config/tmux/plugins" lock="$DOTS_DIR/tmux/plugins.lock" name url commit clone
    say "tmux: plugins"
    while read -r name url commit; do
        case $name in '' | '#'*) continue ;; esac
        if [ ! -d "$dir/$name/.git" ]; then
            git clone -q "$url" "$dir/$name" || { warn "couldn't clone $name"; continue; }
        fi
        [ "$(git -C "$dir/$name" rev-parse HEAD 2>/dev/null)" = "$commit" ] && continue
        git -C "$dir/$name" fetch -q origin 2>/dev/null || true
        git -C "$dir/$name" checkout -q "$commit" || warn "$name: couldn't check out $commit"
    done <"$lock"
    for clone in "$dir"/*/.git; do
        [ -d "$clone" ] || continue
        clone=${clone%/.git}
        name=${clone##*/}
        grep -q "^$name " "$lock" && continue
        rm -rf "$clone"
        echo "    removed $name (not in tmux/plugins.lock)"
    done
}

# Plugins, treesitter parsers and mason tools, so the first real launch
# isn't spent downloading. Each part is a no-op once it's done.
install_nvim() {
    command -v nvim >/dev/null 2>&1 || return 0
    [ "${DOTS_SKIP_NVIM:-0}" = 0 ] || return 0
    say "nvim: plugins"
    # restore, not sync: sync would move plugins past nvim/lazy-lock.json
    nvim --headless "+Lazy! restore" +qa 2>&1 | tail -n 3 || true
    say "nvim: treesitter parsers and mason tools (a few minutes the first time)"
    nvim --headless -c 'lua require("config.bootstrap").run()' 2>&1 | grep -v '^$' || true
}

# btop rewrites its own config, so the theme is set in place rather than linked.
# The yazi flavor is downloaded at the rev and hash in package.toml, a copy
# because ya rewrites that file.
install_theme_extras() {
    local conf="$HOME/.config/btop/btop.conf"
    mkdir -p "$(dirname "$conf")"
    if [ -f "$conf" ] && grep -q '^color_theme' "$conf"; then
        sed 's|^color_theme = .*|color_theme = "catppuccin_mocha"|' "$conf" >"$conf.tmp" && mv "$conf.tmp" "$conf"
    else
        echo 'color_theme = "catppuccin_mocha"' >>"$conf"
    fi
    command -v ya >/dev/null 2>&1 || return 0
    [ -d "$HOME/.config/yazi/flavors/catppuccin-mocha.yazi" ] && return 0
    mkdir -p "$HOME/.config/yazi"
    cp "$DOTS_DIR/theme/yazi-package.toml" "$HOME/.config/yazi/package.toml"
    ya pkg install >/dev/null 2>&1 || warn "yazi flavor failed; run ya pkg install"
}

reload_running() {
    "$DOTS_DIR/scripts/.local/bin/dots" reload || true
}

# --------------------------------------------------------------- doctor

doctor() {
    echo "platform"
    ok "$(platform_name), profile ${PROFILE:-terminal}, packages via $PM"

    echo "packages"
    local row tool
    local missing=''
    # shellcheck disable=SC2046
    while IFS= read -r row; do
        tool=$(row_field "$row" 2)
        tool_present "$tool" || missing="$missing $tool"
    done < <(manifest_rows "$MANIFEST" $(terminal_groups))
    if [ -z "$missing" ]; then ok "system packages: $(terminal_groups)"; else meh "system packages missing:$missing"; fi

    echo "pinned tools"
    local cmd target unpinned=''
    for cmd in "${PINNED_COMMANDS[@]}"; do
        target=$(readlink "$LOCAL_BIN/$cmd" 2>/dev/null || true)
        case $target in "${MISE_DATA_DIR:-$HOME/.local/share/mise}"/*) ;; *) unpinned="$unpinned $cmd" ;; esac
    done
    if [ -z "$unpinned" ]; then ok "${#PINNED_COMMANDS[@]} commands link to mise's pinned versions"; else bad "not linked to a pinned version:$unpinned (dots link)"; fi
    # A prebuilt binary can still refuse to start, on too old a libc for one
    local broken=''
    for cmd in "${PINNED_COMMANDS[@]}"; do
        [ -e "$LOCAL_BIN/$cmd" ] || continue
        case $cmd in
            tmux) "$LOCAL_BIN/$cmd" -V >/dev/null 2>&1 || broken="$broken $cmd" ;;
            *) "$LOCAL_BIN/$cmd" --version >/dev/null 2>&1 || broken="$broken $cmd" ;;
        esac
    done
    if [ -z "$broken" ]; then ok "all of them run"; else bad "won't run on this system:$broken"; fi
    if [ -r "$STATE_DIR/fzf.bash" ] && [ "$STATE_DIR/fzf.bash" -nt "$LOCAL_BIN/fzf" ]; then ok "fzf key bindings from the pinned fzf"
    else meh "fzf key bindings not generated from the pinned fzf (dots link)"; fi
    if [ "$PM" = portage ]; then
        local tmp
        tmp=$(mktemp)
        # shellcheck disable=SC2046
        portage_set_contents "$MANIFEST" dotfiles $(terminal_groups) >"$tmp"
        if cmp -s "$tmp" /etc/portage/sets/dotfiles; then ok "@dotfiles set matches the manifest"
        else meh "/etc/portage/sets/dotfiles differs from the manifest (dots install)"; fi
        rm -f "$tmp"
        grep -qx '@dotfiles' /var/lib/portage/world_sets 2>/dev/null \
            && ok "@dotfiles in world_sets" || meh "@dotfiles not in world_sets (depclean may remove its packages)"
    fi
    local spec name have
    for spec in "${RELEASES[@]}"; do
        name=$(release_field "$spec" 1)
        have=$(release_installed_version "$spec")
        if release_foreign "$spec"; then ok "$name (not ours: $(command -v "$name"))"
        elif [ "$have" = "$(release_field "$spec" 3)" ] && [ -x "$LOCAL_BIN/$name" ]; then ok "$name $have"
        else bad "$name $(release_field "$spec" 3) not installed (have: ${have:-none})"; fi
    done

    echo "links"
    local pkg rel state missing_links=() conflicts=()
    for pkg in "${PACKAGES[@]}"; do
        while IFS= read -r rel; do
            state=$(link_state "$DOTS_DIR/$pkg" "$rel")
            case $state in
                missing) missing_links+=("~/$rel") ;;
                conflict) conflicts+=("~/$rel") ;;
            esac
        done < <(package_files "$DOTS_DIR/$pkg")
    done
    [ ${#missing_links[@]} -eq 0 ] || bad "not linked: ${missing_links[*]}"
    [ ${#conflicts[@]} -eq 0 ] || bad "a file is in the way (install.sh moves it aside): ${conflicts[*]}"
    local dangling
    dangling=$(dangling_links "$DOTS_DIR")
    [ -z "$dangling" ] || bad "dangling links: $(tr '\n' ' ' <<<"$dangling")"
    [ ${#missing_links[@]} -gt 0 ] || [ ${#conflicts[@]} -gt 0 ] || [ -n "$dangling" ] || ok "every package linked"

    echo "environment"
    [ "${DOTS_ENV:-}" = 1 ] && ok "environment.d loaded in this shell" \
        || meh "this shell hasn't loaded ~/.config/environment.d (open a new terminal)"

    echo "toolchains"
    if command -v mise >/dev/null 2>&1; then
        local out
        out=$(mise ls --missing --global 2>/dev/null | awk '{print $1 "@" $2}' | tr '\n' ' ')
        if [ -z "$out" ]; then ok "mise globals installed under ${MISE_DATA_DIR:-~/.local/share/mise}"
        elif [ "$NO_TOOLCHAINS" = 1 ]; then meh "skipped by --no-toolchains: $out"
        else bad "missing: $out(mise install)"; fi
    else
        bad "mise not installed"
    fi
    local d stray=()
    for d in go .cargo .rustup .npm .npm-global .nvm .pyenv .gradle .m2 .nimble .bun .deno; do
        [ -e "$HOME/$d" ] && [ ! -L "$HOME/$d" ] && stray+=("~/$d")
    done
    [ ${#stray[@]} -eq 0 ] && ok "nothing language-specific in ~ (all under ~/.langs)" \
        || meh "toolchain dirs outside ~/.langs: ${stray[*]}"

    echo "git"
    # Not --global: once ~/.gitconfig exists, --global reads only that file and
    # misses ~/.config/git/config (and its local include). From / so no repo's
    # own config answers instead.
    git -C / config --includes user.email >/dev/null 2>&1 \
        && ok "identity: $(git -C / config --includes user.name) <$(git -C / config --includes user.email)>" \
        || bad "no identity: put [user] name/email in ~/.config/git/local"
    [ ! -e "$HOME/.gitconfig" ] \
        || meh "~/.gitconfig exists: 'git config --global' now writes there, not ~/.config/git (move it into ~/.config/git/local)"

    echo "running configs"
    if tmux list-sessions >/dev/null 2>&1; then
        local loaded newest
        loaded=$(tmux show -gqv @dots-loaded)
        newest=$(file_mtime "$HOME/.config/tmux/tmux.conf")
        if [ -n "$loaded" ] && [ "$loaded" -ge "$newest" ]; then ok "tmux config current"
        else bad "tmux is running an older tmux.conf (dots reload)"; fi
    else
        ok "no tmux server"
    fi

    echo "repo"
    if git -C "$DOTS_DIR" rev-parse >/dev/null 2>&1; then
        [ -z "$(git -C "$DOTS_DIR" status --porcelain)" ] && ok "clean" || meh "uncommitted changes in $DOTS_DIR"
    else
        meh "$DOTS_DIR isn't a git repository yet"
    fi

    echo
    if [ "$DOCTOR_FAILS" -gt 0 ]; then
        echo "$DOCTOR_FAILS problem(s), $DOCTOR_WARNS warning(s)"
        return 1
    fi
    echo "all good ($DOCTOR_WARNS warning(s))"
}

# --------------------------------------------------------------- main

finish() {
    if [ -d "$BACKUP_DIR" ]; then
        say "done. Files that were in the way are in ${BACKUP_DIR/#"$HOME"/\~}"
    else
        say "done."
    fi
    echo "    open a new terminal (or log in again) to pick up the environment."
}

run_desktop() {
    local rice="${RICE_DIR:-$HOME/.rice}"
    if [ ! -x "$rice/install.sh" ]; then
        warn "the desktop lives in a separate repo; clone it to ~/.rice and run ./install.sh desktop again"
        return 0
    fi
    say "desktop: $rice/install.sh"
    NO_SUDO=$NO_SUDO "$rice/install.sh"
}

show_plan() {
    say "plan for $(platform_name): profile ${PROFILE:-terminal}, packages via $PM"
    # shellcheck disable=SC2046
    plan_manifest "$MANIFEST" dotfiles $(terminal_groups)
    echo "  pinned, from mise: $(sed -n 's/^"\{0,1\}\([^" =]*\)"\{0,1\} *= *"\([^"]*\)".*/\1@\2/p' "$PINS_FILE" | tr '\n' ' ')"
    echo "  links: ${PACKAGES[*]}"
    [ "$NO_TOOLCHAINS" = 1 ] || echo "  toolchains: mise install (langs/.config/mise/config.toml)"
    if [ "${PROFILE:-terminal}" = desktop ]; then echo "  then: ~/.rice/install.sh (--dry-run to see its plan)"; fi
}

ACTION=install
while [ $# -gt 0 ]; do
    case $1 in
        terminal | desktop) PROFILE=$1 ;;
        --with) shift; WITH=${1:-} ;;
        --with=*) WITH=${1#--with=} ;;
        --no-sudo) NO_SUDO=1 ;;
        --no-toolchains) NO_TOOLCHAINS=1 ;;
        --dry-run) DRY_RUN=1 ;;
        --link) ACTION=link ;;
        --doctor) ACTION=doctor ;;
        --outdated) ACTION=outdated ;;
        -h | --help) sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $1" >&2; sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1 ;;
    esac
    shift
done

detect_platform

case $ACTION in
    doctor) load_env; doctor; exit ;;
    outdated) outdated_releases "${RELEASES[@]}"; exit ;;
    link)
        install_releases
        setup_ssh
        link_packages "$DOTS_DIR" "${PACKAGES[@]}"
        prune_dangling_links "$DOTS_DIR"
        reload_user_manager
        load_env
        install_pinned_tools
        finish
        exit ;;
esac

if [ "${PROFILE:-terminal}" = desktop ] && { [ "$PLATFORM" != linux ] || [ "$IS_WSL" = 1 ]; }; then
    echo "error: the desktop profile is Linux only; on $(platform_name) use the terminal profile" >&2
    exit 1
fi

if [ "$DRY_RUN" = 1 ]; then
    load_env
    show_plan
    exit 0
fi

preflight
save_conf
install_system_packages
install_releases
setup_ssh
link_packages "$DOTS_DIR" "${PACKAGES[@]}"
prune_dangling_links "$DOTS_DIR"
reload_user_manager
load_env
install_pinned_tools
report_missing "$MANIFEST" $(terminal_groups)
install_toolchains
install_tmux_plugins
install_nvim
install_theme_extras
reload_running
[ "${PROFILE:-terminal}" != desktop ] || run_desktop
finish
