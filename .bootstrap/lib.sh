# shellcheck shell=bash
# Shared by install.sh, ~/.rice/install.sh and scripts/.local/bin/dots: output,
# pinned GitHub release tools, and the symlink farm (a small stow replacement, so
# a bare machine needs nothing but bash and coreutils to link the configs).
#
# Written for bash 3.2 and BSD userland, so a stock Mac can run it: no mapfile,
# no find -printf, no stat -c, no install -D.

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

# ---------------------------------------------------------------- releases
#
# The one tool installed before anything else (mise): the pinned release from
# GitHub, into ~/.local/bin. The pins are in install.sh's RELEASES; bumping one and
# re-running install.sh upgrades it.

case "$(uname -m)" in
    x86_64 | amd64)  RELEASE_ARCH=x64 ;;
    aarch64 | arm64) RELEASE_ARCH=arm64 ;;
    *)               RELEASE_ARCH="" ;;
esac
case "$(uname -s)" in
    Darwin) RELEASE_OS=macos ;;
    *)      RELEASE_OS=linux ;;
esac

# release_field <spec> <n>: specs are "name|repo|tag|asset|binaries|sha256s",
# sha256s being os-arch=hash pairs, comma-separated.
release_field() { cut -d'|' -f"$2" <<<"$1"; }

# The pinned SHA-256 of this platform's asset, or nothing.
release_sha256() {
    release_field "$1" 6 | tr ',' '\n' | sed -n "s/^$RELEASE_OS-$RELEASE_ARCH=//p"
}

file_sha256() {
    if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

# The asset name with {tag}, {os}, {arch} filled in.
release_asset() {
    local spec=$1 asset
    asset=$(release_field "$spec" 4)
    asset=${asset//\{tag\}/$(release_field "$spec" 3)}
    asset=${asset//\{os\}/$RELEASE_OS}
    asset=${asset//\{arch\}/$RELEASE_ARCH}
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

# fetch_release <spec> <tmpdir>: download, check against the pinned hash,
# unpack, install the binaries. No pinned hash for this platform, no install.
fetch_release() {
    local spec=$1 tmp=$2 asset url bin match want have
    asset=$(release_asset "$spec")
    url="https://github.com/$(release_field "$spec" 2)/releases/download/$(release_field "$spec" 3)/$asset"
    want=$(release_sha256 "$spec")
    [ -n "$want" ] || { warn "no pinned sha256 for $asset (install.sh RELEASES); not installing it"; return 1; }
    curl -fsSL --retry 2 "$url" -o "$tmp/$asset" || { warn "couldn't download $url"; return 1; }
    have=$(file_sha256 "$tmp/$asset")
    [ "$have" = "$want" ] || { warn "$asset: sha256 $have, but $want is pinned; not installing it"; return 1; }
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

# package_files <dir>: paths relative to the package directory, one per line.
package_files() {
    (cd "$1" && find . \( -type f -o -type l \) ! -name '*.md' ! -name '*.lock' ! -name 'yazi-package.toml' | sed 's|^\./||') | sort
}

# link_state <dir> <rel>: linked | missing | conflict
link_state() {
    local src="$1/$2" dst="$HOME/$2"
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
        echo linked
    elif [ -e "$dst" ] || [ -L "$dst" ]; then
        echo conflict
    else
        echo missing
    fi
}

# link_package <dir>: the package at that absolute path, into $HOME.
link_package() {
    local dir=$1 rel dst
    while IFS= read -r rel; do
        dst="$HOME/$rel"
        case $(link_state "$dir" "$rel") in
            linked) continue ;;
            conflict)
                mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
                mv "$dst" "$BACKUP_DIR/$rel"
                echo "    moved aside ~/$rel"
                ;;
        esac
        mkdir -p "$(dirname "$dst")"
        ln -s "$dir/$rel" "$dst"
        echo "    linked ~/$rel"
    done < <(package_files "$dir")
}

# link_packages <root> <name...>
link_packages() {
    local root=$1 pkg
    shift
    for pkg; do
        say "linking $pkg"
        link_package "$root/$pkg"
    done
}

# Links under $HOME pointing into a repo at files that no longer exist, left
# behind when a file is removed or renamed in a package.
dangling_links() {
    local root=$1 link
    find "$HOME" -maxdepth 1 -type l -lname "$root/*" 2>/dev/null | while IFS= read -r link; do
        [ -e "$link" ] || printf '%s\n' "$link"
    done
    find "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/share" "$HOME/.ssh" -type l -lname "$root/*" 2>/dev/null | while IFS= read -r link; do
        [ -e "$link" ] || printf '%s\n' "$link"
    done
    return 0
}

prune_dangling_links() {
    local link
    while IFS= read -r link; do
        echo "    removed dangling ${link/#"$HOME"/\~}"
        rm -f -- "$link"
    done < <(dangling_links "$1")
}

# The seconds-since-epoch mtime of a file, GNU or BSD.
file_mtime() {
    stat -L -c %Y "$1" 2>/dev/null || stat -L -f %m "$1" 2>/dev/null || echo 0
}

# shellcheck source=.bootstrap/platform.sh
. "$BOOTSTRAP_DIR/platform.sh"
