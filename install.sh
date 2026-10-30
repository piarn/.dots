#!/usr/bin/env bash
# Puts this repo onto a Gentoo machine. Safe to re-run: every step only does
# what's missing.
#
#   ./install.sh               packages (sudo), release tools, links, toolchains, nvim plugins
#   ./install.sh --link        links + release tools only: no sudo, no emerge
#   ./install.sh --doctor      read-only health check, exits 1 on a failure
#   ./install.sh --outdated    pinned release tools vs. their latest upstream tag
#
# Terminal tools only. The desktop (sway, foot, quickshell, ...) belongs to a
# separate ~/.rice repo layered on top.
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "error: run install.sh as yourself, not with sudo; it asks for sudo where it needs it" >&2
    exit 1
fi

DOTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=.bootstrap/lib.sh
. "$DOTS_DIR/.bootstrap/lib.sh"

# Top-level directories linked into $HOME (see .bootstrap/lib.sh, "links").
PACKAGES=(bash env git langs nvim scripts tmux)

# name|github repo|tag|asset ({tag} {arch} {triple} filled in)|binaries
RELEASES=(
    "mise|jdx/mise|v2026.10.23|mise-{tag}-linux-{arch}.tar.gz|mise"
)

# --------------------------------------------------------------- steps

preflight() {
    local problems=() bin
    say "preflight (read-only)"
    [ -r /etc/gentoo-release ] || problems+=("not Gentoo: @dotfiles is a portage set (try --link)")
    for bin in sudo git curl portageq emerge; do
        command -v "$bin" >/dev/null 2>&1 || problems+=("'$bin' not on PATH")
    done
    curl -fsS --head --max-time 10 https://github.com >/dev/null 2>&1 \
        || problems+=("can't reach https://github.com")
    if [ ${#problems[@]} -gt 0 ]; then
        printf 'error: preflight failed, nothing was changed:\n' >&2
        printf '  - %s\n' "${problems[@]}" >&2
        exit 1
    fi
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
    # shellcheck source=bash/.config/bash/env.sh
    . "$DOTS_DIR/bash/.config/bash/env.sh"
}

# mise's global toolchains (langs/.config/mise/config.toml) into ~/.langs/mise.
install_toolchains() {
    command -v mise >/dev/null 2>&1 || return 0
    mkdir -p "$HOME/.langs"
    say "toolchains (mise install, into ~/.langs/mise)"
    mise install --yes || warn "mise install failed; run it again later"
}

# Plugins, treesitter parsers and mason tools, so the first real launch
# isn't spent downloading. Each part is a no-op once it's done.
install_nvim() {
    command -v nvim >/dev/null 2>&1 || return 0
    say "nvim: plugins"
    nvim --headless "+Lazy! sync" +qa 2>&1 | tail -n 3 || true
    say "nvim: treesitter parsers and mason tools (a few minutes the first time)"
    nvim --headless -c 'lua require("config.bootstrap").run()' 2>&1 | grep -v '^$' || true
}

reload_running() {
    "$DOTS_DIR/scripts/.local/bin/dots" reload || true
}

# --------------------------------------------------------------- doctor

doctor() {
    echo "packages"
    if [ -r /etc/gentoo-release ]; then
        local missing=() stale=()
        mapfile -t missing < <(missing_atoms)
        mapfile -t stale < <(stale_portage_files)
        if [ ${#missing[@]} -eq 0 ]; then ok "@dotfiles installed"; else bad "not installed: ${missing[*]}"; fi
        if [ ${#stale[@]} -eq 0 ]; then ok "/etc/portage files match the repo"; else bad "out of date: $(printf '%s ' "${stale[@]#*:}")"; fi
        grep -qx '@dotfiles' /var/lib/portage/world_sets 2>/dev/null \
            && ok "@dotfiles in world_sets" || meh "@dotfiles not in world_sets (depclean may remove its packages)"
    else
        meh "not Gentoo: package checks skipped"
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
            state=$(link_state "$pkg" "$rel")
            case $state in
                missing) missing_links+=("~/$rel") ;;
                conflict) conflicts+=("~/$rel") ;;
            esac
        done < <(package_files "$pkg")
    done
    [ ${#missing_links[@]} -eq 0 ] || bad "not linked: ${missing_links[*]}"
    [ ${#conflicts[@]} -eq 0 ] || bad "a file is in the way (install.sh moves it aside): ${conflicts[*]}"
    local dangling
    dangling=$(dangling_links)
    [ -z "$dangling" ] || bad "dangling links: $(tr '\n' ' ' <<<"$dangling")"
    [ ${#missing_links[@]} -gt 0 ] || [ ${#conflicts[@]} -gt 0 ] || [ -n "$dangling" ] || ok "every package linked"

    echo "environment"
    [ "${DOTS_ENV:-}" = 1 ] && ok "environment.d loaded in this shell" \
        || meh "this shell hasn't loaded ~/.config/environment.d (open a new terminal)"

    echo "toolchains"
    if command -v mise >/dev/null 2>&1; then
        local out
        out=$(mise ls --missing --global 2>/dev/null | awk '{print $1 "@" $2}' | tr '\n' ' ')
        if [ -z "$out" ]; then ok "mise globals installed under ${MISE_DATA_DIR:-~/.local/share/mise}"; else bad "missing: $out(mise install)"; fi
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
    git config --global --includes user.email >/dev/null 2>&1 \
        && ok "identity: $(git config --global --includes user.name) <$(git config --global --includes user.email)>" \
        || bad "no identity: put [user] name/email in ~/.config/git/local"

    echo "running configs"
    if tmux list-sessions >/dev/null 2>&1; then
        local loaded newest
        loaded=$(tmux show -gqv @dots-loaded)
        newest=$(stat -L -c %Y "$HOME/.config/tmux/tmux.conf" 2>/dev/null || echo 0)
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

case "${1:-}" in
    --doctor) load_env; doctor; exit ;;
    --outdated) outdated_releases "${RELEASES[@]}"; exit ;;
    --link)
        install_releases
        link_packages "${PACKAGES[@]}"
        prune_dangling_links
        reload_user_manager
        finish
        exit ;;
    '') ;;
    *) sed -n '5,8p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1 ;;
esac

preflight
install_portage_files
install_packages
install_releases
link_packages "${PACKAGES[@]}"
prune_dangling_links
reload_user_manager
load_env
install_toolchains
install_nvim
reload_running
finish
