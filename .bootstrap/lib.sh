# shellcheck shell=bash
# Shared by install.sh and scripts/.local/bin/dots: output, portage, pinned
# GitHub release tools, and the symlink farm (a small stow replacement, so a
# bare machine needs nothing but bash and coreutils to link the configs).

DOTS_DIR=${DOTS_DIR:-"$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"}
BOOTSTRAP_DIR="$DOTS_DIR/.bootstrap"
LOCAL_BIN="$HOME/.local/bin"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
RELEASE_VERSION_DIR="$STATE_DIR/releases"
BACKUP_DIR="$STATE_DIR/backup/$(date +%Y%m%d-%H%M%S)"

# ---------------------------------------------------------------- output

say()  { printf '==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

# --doctor's three outcomes; FAILS decides the exit code.
DOCTOR_FAILS=0
DOCTOR_WARNS=0
ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; DOCTOR_FAILS=$((DOCTOR_FAILS + 1)); }
meh()  { printf '  warn  %s\n' "$*"; DOCTOR_WARNS=$((DOCTOR_WARNS + 1)); }

# ---------------------------------------------------------------- portage
#
# Packages live in one portage set, .bootstrap/portage/sets/dotfiles, copied
# to /etc/portage/sets/dotfiles. `emerge --noreplace @dotfiles` records the
# set (not each package) in the world file, so deleting a line from the set
# and running `emerge --depclean` removes that package again.

PORTAGE_SRC="$BOOTSTRAP_DIR/portage"
PORTAGE_FILES=(
    "sets/dotfiles:/etc/portage/sets/dotfiles"
)

# The set's atoms, without comments or blank lines.
set_atoms() {
    sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$PORTAGE_SRC/sets/dotfiles"
}

# Atoms from the set that aren't installed. portageq reads the vdb, no root.
missing_atoms() {
    local atom
    while read -r atom; do
        portageq has_version / "$atom" 2>/dev/null || echo "$atom"
    done < <(set_atoms)
}

# The /etc/portage files that differ from the repo's copies, one "src:dst"
# per line.
stale_portage_files() {
    local entry
    for entry in "${PORTAGE_FILES[@]}"; do
        cmp -s "$PORTAGE_SRC/${entry%%:*}" "${entry#*:}" || echo "$entry"
    done
}

install_portage_files() {
    local entry stale=()
    mapfile -t stale < <(stale_portage_files)
    [ ${#stale[@]} -gt 0 ] || return 0
    for entry in "${stale[@]}"; do
        say "writing ${entry#*:}"
        sudo install -Dm644 "$PORTAGE_SRC/${entry%%:*}" "${entry#*:}"
    done
}

# emerge keeps the user's EMERGE_DEFAULT_OPTS (--ask --verbose here), so the
# merge list is shown and confirmed as usual. With snapper set up for /, the
# merge runs inside a pre/post snapshot pair, like the `update` alias.
install_packages() {
    local missing=()
    mapfile -t missing < <(missing_atoms)
    if [ ${#missing[@]} -eq 0 ] && grep -qx '@dotfiles' /var/lib/portage/world_sets 2>/dev/null; then
        say "@dotfiles already installed"
        return
    fi
    [ ${#missing[@]} -eq 0 ] || say "emerging @dotfiles (missing: ${missing[*]})"
    local cmd=(emerge --noreplace @dotfiles)
    if command -v snapper >/dev/null 2>&1 && sudo snapper -c root get-config >/dev/null 2>&1; then
        sudo snapper -c root create -d "dotfiles: emerge @dotfiles" --command "${cmd[*]}"
    else
        sudo "${cmd[@]}"
    fi
}

# ---------------------------------------------------------------- releases
#
# Tools that aren't in the Gentoo tree (mise): the pinned release from
# GitHub, into ~/.local/bin. The pins are in install.sh's RELEASES; bumping one and
# re-running install.sh upgrades it.

case "$(uname -m)" in
    x86_64)  RELEASE_TRIPLE=x86_64-unknown-linux-gnu; RELEASE_ARCH=x64 ;;
    aarch64) RELEASE_TRIPLE=aarch64-unknown-linux-gnu; RELEASE_ARCH=arm64 ;;
    *)       RELEASE_TRIPLE=""; RELEASE_ARCH="" ;;
esac

# release_field <spec> <n>: specs are "name|repo|tag|asset|binaries".
release_field() { cut -d'|' -f"$2" <<<"$1"; }

# The asset name with {tag}, {arch}, {triple} filled in.
release_asset() {
    local spec=$1 asset
    asset=$(release_field "$spec" 4)
    asset=${asset//\{tag\}/$(release_field "$spec" 3)}
    asset=${asset//\{arch\}/$RELEASE_ARCH}
    asset=${asset//\{triple\}/$RELEASE_TRIPLE}
    echo "$asset"
}

release_installed_version() {
    cat "$RELEASE_VERSION_DIR/$(release_field "$1" 1)" 2>/dev/null || true
}

# A copy of the tool that isn't ours (an emerged one, say) is left alone.
release_foreign() {
    local name
    name=$(release_field "$1" 1)
    [ ! -e "$LOCAL_BIN/$name" ] && command -v "$name" >/dev/null 2>&1
}

install_release() {
    local spec=$1 name repo tag
    name=$(release_field "$spec" 1)
    repo=$(release_field "$spec" 2)
    tag=$(release_field "$spec" 3)

    [ "$(release_installed_version "$spec")" = "$tag" ] && [ -x "$LOCAL_BIN/$name" ] && return
    release_foreign "$spec" && return
    [ -n "$RELEASE_ARCH" ] || { warn "no $name release for $(uname -m); install it by hand"; return; }

    say "installing $name $tag (github.com/$repo)"
    local tmp
    tmp=$(mktemp -d)
    fetch_release "$spec" "$tmp" && echo "$tag" >"$RELEASE_VERSION_DIR/$name"
    rm -rf "$tmp"
}

# fetch_release <spec> <tmpdir>: download, unpack, install the binaries.
fetch_release() {
    local spec=$1 tmp=$2 asset url bin match
    asset=$(release_asset "$spec")
    url="https://github.com/$(release_field "$spec" 2)/releases/download/$(release_field "$spec" 3)/$asset"
    curl -fsSL --retry 2 "$url" -o "$tmp/$asset" || { warn "couldn't download $url"; return 1; }
    case "$asset" in
        *.tar.gz) tar -xzf "$tmp/$asset" -C "$tmp" ;;
        *.zip)    unzip -q "$tmp/$asset" -d "$tmp" ;;
        *)        warn "unknown archive type: $asset"; return 1 ;;
    esac
    mkdir -p "$LOCAL_BIN" "$RELEASE_VERSION_DIR"
    for bin in $(release_field "$spec" 5 | tr ',' ' '); do
        match=$(find "$tmp" -type f -name "$bin" -perm -u+x | head -1)
        [ -n "$match" ] || { warn "$asset has no '$bin'"; return 1; }
        install -m755 "$match" "$LOCAL_BIN/$bin"
    done
}

# Latest upstream tag per pinned tool, for `install.sh --outdated`.
outdated_releases() {
    local spec name repo tag latest
    for spec; do
        name=$(release_field "$spec" 1)
        repo=$(release_field "$spec" 2)
        tag=$(release_field "$spec" 3)
        latest=$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" 2>/dev/null \
            | sed -n 's/^ *"tag_name": *"\([^"]*\)".*/\1/p')
        if [ -z "$latest" ]; then
            printf '  %-8s %-14s (couldn'\''t ask GitHub)\n' "$name" "$tag"
        elif [ "$latest" = "$tag" ]; then
            printf '  %-8s %-14s current\n' "$name" "$tag"
        else
            printf '  %-8s %-14s -> %s\n' "$name" "$tag" "$latest"
        fi
    done
}

# ---------------------------------------------------------------- links
#
# Each top-level package directory mirrors $HOME; every file in it becomes a
# symlink at the same path under $HOME (directories are created, never
# linked, so other programs can still write next to our files). Whatever is
# already at a target is moved into $BACKUP_DIR first: the repo always wins
# and nothing is lost.

# package_files <pkg>: paths relative to the package, one per line.
package_files() {
    (cd "$DOTS_DIR/$1" && find . \( -type f -o -type l \) ! -name '*.md' -printf '%P\n') | sort
}

# link_state <pkg> <rel>: linked | missing | conflict
link_state() {
    local src="$DOTS_DIR/$1/$2" dst="$HOME/$2"
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
        echo linked
    elif [ -e "$dst" ] || [ -L "$dst" ]; then
        echo conflict
    else
        echo missing
    fi
}

link_package() {
    local pkg=$1 rel src dst
    while IFS= read -r rel; do
        src="$DOTS_DIR/$pkg/$rel"
        dst="$HOME/$rel"
        case $(link_state "$pkg" "$rel") in
            linked) continue ;;
            conflict)
                mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
                mv "$dst" "$BACKUP_DIR/$rel"
                echo "    moved aside ~/$rel"
                ;;
        esac
        mkdir -p "$(dirname "$dst")"
        ln -s "$src" "$dst"
        echo "    linked ~/$rel"
    done < <(package_files "$pkg")
}

unlink_package() {
    local pkg=$1 rel
    while IFS= read -r rel; do
        [ "$(link_state "$pkg" "$rel")" = linked ] && rm -f "$HOME/$rel"
    done < <(package_files "$pkg")
}

link_packages() {
    local pkg
    for pkg; do
        say "linking $pkg"
        link_package "$pkg"
    done
}

# Links under $HOME pointing into this repo at files that no longer exist —
# left behind when a file is removed or renamed in a package.
dangling_links() {
    find "$HOME" -maxdepth 1 -xtype l -lname "$DOTS_DIR/*" -printf '%p\n' 2>/dev/null
    find "$HOME/.config" "$HOME/.local" -xtype l -lname "$DOTS_DIR/*" -printf '%p\n' 2>/dev/null
    return 0
}

prune_dangling_links() {
    local link
    while IFS= read -r link; do
        echo "    removed dangling ${link/#"$HOME"/\~}"
        rm -f -- "$link"
    done < <(dangling_links)
}
