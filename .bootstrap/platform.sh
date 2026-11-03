# shellcheck shell=bash
# Which machine is this, and how do packages get onto it. Sourced by lib.sh.
# Written for bash 3.2, because that's what a stock Mac runs install.sh with.
#
# PLATFORM   linux | macos
# IS_WSL     1 inside WSL
# PM         portage | apt | dnf | pacman | zypper | brew | none
#
# PM none is a real answer, not a failure: an immutable distro, an unknown one,
# or a managed work machine run with --no-sudo. The pinned tools come from mise
# either way, so only the system packages are affected, and they get reported.

PLATFORM=linux
IS_WSL=0
PM=none
NO_SUDO=${NO_SUDO:-0}

detect_platform() {
    case "$(uname -s)" in
        Darwin) PLATFORM=macos ;;
        Linux)
            PLATFORM=linux
            grep -qi microsoft /proc/version 2>/dev/null && IS_WSL=1
            ;;
        *) PLATFORM=$(uname -s | tr '[:upper:]' '[:lower:]') ;;
    esac

    if [ "$PLATFORM" = macos ]; then
        command -v brew >/dev/null 2>&1 && PM=brew
        return 0
    fi
    # rpm-ostree systems have a read-only /usr, whatever tools they ship
    [ -e /run/ostree-booted ] && { PM=none; return 0; }
    # Order matters only where a distro ships more than one of these
    if command -v emerge >/dev/null 2>&1; then PM=portage
    elif command -v pacman >/dev/null 2>&1; then PM=pacman
    elif command -v apt-get >/dev/null 2>&1; then PM=apt
    elif command -v dnf >/dev/null 2>&1; then PM=dnf
    elif command -v zypper >/dev/null 2>&1; then PM=zypper
    fi
    # Without root rights a system package manager can't be used. brew never
    # wants sudo, and root (a container) doesn't need it.
    if [ "$PM" != none ] && [ "$PM" != brew ] && [ "$(id -u)" -ne 0 ]; then
        if [ "$NO_SUDO" = 1 ] || ! command -v sudo >/dev/null 2>&1; then
            PM=none
        fi
    fi
}

platform_name() {
    local name=$PLATFORM id=''
    [ "$IS_WSL" = 1 ] && name="$name (WSL)"
    if [ -r /etc/os-release ]; then
        id=$(sed -n 's/^ID=//p' /etc/os-release | tr -d "\"'")
        [ -z "$id" ] || name="$id, $name"
    fi
    echo "$name"
}

# Runs a command as root, directly when already root.
as_root() {
    if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

# The manifest column for a package manager: group tool gentoo apt dnf pacman
# zypper brew.
pm_column() {
    case $1 in
        portage) echo 3 ;; apt) echo 4 ;; dnf) echo 5 ;; pacman) echo 6 ;;
        zypper) echo 7 ;; brew) echo 8 ;; *) echo 0 ;;
    esac
}

# manifest_rows <file> <group...>: the file's rows in those groups.
manifest_rows() {
    local file=$1 want
    shift
    want=" $* "
    while IFS= read -r line; do
        case $line in '' | '#'*) continue ;; esac
        case "$want" in *" ${line%%	*} "*) printf '%s\n' "$line" ;; esac
    done <"$file"
}

# Field n of a tab-separated row.
row_field() { printf '%s\n' "$1" | cut -f"$2"; }

# True if the manifest's "tool" is there: a command, a command with arguments to
# run, font:<family> or file:<path>.
tool_present() {
    case $1 in
        font:*) command -v fc-list >/dev/null 2>&1 && fc-list : family 2>/dev/null | grep -qF "${1#font:}" ;;
        file:*) [ -e "${1#file:}" ] ;;
        *' '*) ${1} >/dev/null 2>&1 ;;
        # Debian's imv package only has the variants' names
        imv) command -v imv >/dev/null 2>&1 || command -v imv-wayland >/dev/null 2>&1 ;;
        *) command -v "$1" >/dev/null 2>&1 ;;
    esac
}

# Hands the packages to the system's package manager. Each one is installed by
# itself on a retry, so one unavailable package can't cost the whole list.
pm_install() {
    [ $# -gt 0 ] || return 0
    pm_install_all "$@" && return 0
    warn "installing them together failed; trying one at a time"
    local pkg
    for pkg; do
        pm_install_all "$pkg" || warn "couldn't install $pkg"
    done
}

# a|b: the first of the alternatives this distro has.
pm_pick() {
    local alt rest=$1
    case $rest in *'|'*) ;; *) echo "$rest"; return ;; esac
    if [ "$PM" = apt ] && [ "${APT_UPDATED:-0}" = 0 ]; then
        as_root apt-get update -qq || true
        APT_UPDATED=1
    fi
    while [ -n "$rest" ]; do
        alt=${rest%%|*}
        case $rest in *'|'*) rest=${rest#*|} ;; *) rest='' ;; esac
        case $PM in
            apt) [ -n "$(apt-cache show "$alt" 2>/dev/null)" ] && { echo "$alt"; return; } ;;
            *) echo "$alt"; return ;;
        esac
    done
}

pm_install_all() {
    case $PM in
        apt)
            [ "${APT_UPDATED:-0}" = 1 ] || { as_root apt-get update -qq || return 1; APT_UPDATED=1; }
            as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends "$@"
            ;;
        dnf) as_root dnf install -y --setopt=install_weak_deps=False "$@" ;;
        pacman) as_root pacman -S --needed --noconfirm "$@" ;;
        zypper) as_root zypper --non-interactive install --no-recommends "$@" ;;
        brew) brew install "$@" ;;
        *) return 1 ;;
    esac
}

# The full-system upgrade command for this machine (dots upgrade).
pm_upgrade() {
    case $PM in
        portage)
            if command -v snapper >/dev/null 2>&1 && as_root snapper -c root get-config >/dev/null 2>&1; then
                as_root snapper -c root create -d "emerge @world" --command "emerge -avuDN @world"
            else
                as_root emerge -avuDN @world
            fi
            ;;
        apt) as_root apt-get update && as_root apt-get -y upgrade ;;
        dnf) as_root dnf upgrade -y ;;
        pacman) as_root pacman -Syu ;;
        zypper) as_root zypper --non-interactive update ;;
        brew) brew update && brew upgrade ;;
        *) warn "no system package manager in use here"; return 1 ;;
    esac
}

# ---------------------------------------------------------------- installing
#
# install_manifest <file> <portage-set-name> <group...>
# Portage gets a set, others get package names.

install_manifest() {
    local file=$1 set_name=$2
    shift 2
    local row tool col pkg
    local pkgs=''

    if [ "$PM" = portage ]; then
        install_portage_set "$file" "$set_name" "$@"
    elif [ "$PM" != none ]; then
        col=$(pm_column "$PM")
        while IFS= read -r row; do
            tool=$(row_field "$row" 2)
            tool_present "$tool" && continue
            pkg=$(row_field "$row" "$col")
            [ "$pkg" = - ] && continue
            pkg=$(pm_pick "$pkg")
            [ -n "$pkg" ] || continue
            pkgs="$pkgs $(printf '%s' "$pkg" | tr ',' ' ')"
        done < <(manifest_rows "$file" "$@")
        if [ -n "$pkgs" ]; then
            say "installing with $PM:$pkgs"
            # shellcheck disable=SC2086
            pm_install $pkgs
        else
            say "system packages already installed"
        fi
    fi
    hash -r 2>/dev/null || true
}

# Whatever the manifest's tools are still missing.
report_missing() {
    local file=$1 row tool missing=''
    shift
    while IFS= read -r row; do
        tool=$(row_field "$row" 2)
        tool_present "$tool" || missing="$missing ${tool%% *}"
    done < <(manifest_rows "$file" "$@")
    [ -z "$missing" ] || warn "not installed:$missing"
}

# Prints what install_manifest would do, changing nothing.
plan_manifest() {
    local file=$1 set_name=$2
    shift 2
    local row tool col pkg pm_list='' none_list='' have=0
    col=$(pm_column "$PM")
    while IFS= read -r row; do
        tool=$(row_field "$row" 2)
        if tool_present "$tool"; then
            have=$((have + 1))
            continue
        fi
        pkg=-
        [ "$col" = 0 ] || pkg=$(row_field "$row" "$col")
        if [ "$pkg" != - ]; then pm_list="$pm_list $pkg"; else none_list="$none_list ${tool%% *}"; fi
    done < <(manifest_rows "$file" "$@")
    echo "  system packages already there: $have"
    if [ "$PM" = portage ]; then echo "  portage: @$set_name${pm_list:+, adding$pm_list}"
    else echo "  $PM:${pm_list:- nothing to install}"; fi
    [ -z "$none_list" ] || echo "  unavailable here:$none_list"
}

# ---------------------------------------------------------------- portage
#
# The set is generated from the manifest, so one file says what's needed on
# every system. `emerge --noreplace @set` records the set (not each package) in
# the world file, so dropping a row and running `emerge --depclean` removes it.

portage_set_contents() {
    local file=$1 set_name=$2 row pkg
    shift 2
    echo "# @$set_name: generated by install.sh from ${file##*/}. Edit that, not this."
    while IFS= read -r row; do
        pkg=$(row_field "$row" 3)
        [ "$pkg" = - ] && continue
        printf '%s\n' "$pkg" | tr ',' '\n'
    done < <(manifest_rows "$file" "$@")
}

# Writes the set and the directory of portage snippets next to the manifest.
install_portage_files() {
    local file=$1 set_name=$2 src
    shift 2
    src="$(dirname "$file")/portage"
    local rel tmp
    tmp=$(mktemp)
    portage_set_contents "$file" "$set_name" "$@" >"$tmp"
    if ! cmp -s "$tmp" "/etc/portage/sets/$set_name"; then
        say "writing /etc/portage/sets/$set_name"
        as_root install -Dm644 "$tmp" "/etc/portage/sets/$set_name"
    fi
    rm -f "$tmp"
    [ -d "$src" ] || return 0
    while IFS= read -r rel; do
        cmp -s "$src/$rel" "/etc/portage/$rel" && continue
        say "writing /etc/portage/$rel"
        as_root install -Dm644 "$src/$rel" "/etc/portage/$rel"
    done < <(cd "$src" && find package.use package.accept_keywords -type f 2>/dev/null | sort)
}

# Atoms in the generated set that aren't installed. portageq reads the vdb, so
# no root is needed.
portage_missing_atoms() {
    local atom
    while IFS= read -r atom; do
        case $atom in '' | '#'*) continue ;; esac
        portageq has_version / "$atom" 2>/dev/null || echo "$atom"
    done < <(portage_set_contents "$@")
}

# emerge keeps the user's EMERGE_DEFAULT_OPTS, so the merge list is shown and
# confirmed as usual. With snapper set up for /, the merge runs inside a
# pre/post snapshot pair.
install_portage_set() {
    local file=$1 set_name=$2 missing
    shift 2
    install_portage_files "$file" "$set_name" "$@"
    missing=$(portage_missing_atoms "$file" "$set_name" "$@")
    if [ -z "$missing" ] && grep -qx "@$set_name" /var/lib/portage/world_sets 2>/dev/null; then
        say "@$set_name already installed"
        return 0
    fi
    [ -z "$missing" ] || say "emerging @$set_name, missing: $(printf '%s ' $missing)"
    local cmd="emerge --noreplace @$set_name"
    if command -v snapper >/dev/null 2>&1 && as_root snapper -c root get-config >/dev/null 2>&1; then
        as_root snapper -c root create -d "dots: $cmd" --command "$cmd"
    else
        # shellcheck disable=SC2086
        as_root $cmd
    fi
}
