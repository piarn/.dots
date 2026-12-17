#!/usr/bin/env bash
# Link every file under core/ into $HOME; with --desktop, desktop/ too.
# Directories are created, never linked. Anything else already at a target moves
# to ~/.local/state/dots/backup/<time>/ first. Safe to re-run: links that are
# already right are left alone.
set -euo pipefail

parts=(core)
for a; do
    case $a in
    --desktop) parts+=(desktop) ;;
    *) echo "usage: $0 [--desktop]" >&2; exit 2 ;;
    esac
done

root=$(cd "$(dirname "$0")" && pwd)
bak=${XDG_STATE_HOME:-$HOME/.local/state}/dots/backup/$(date +%Y%m%d-%H%M%S)

for p in "${parts[@]}"; do
    src=$root/$p
    cd "$src"
    find . \( -type f -o -type l \) -print0 | sort -z | while IFS= read -r -d '' f; do
        f=${f#./}
        t=$HOME/$f
        [ "$(readlink -- "$t" 2>/dev/null)" = "$src/$f" ] && continue
        mkdir -p -- "$(dirname -- "$t")"
        if [ -e "$t" ] || [ -L "$t" ]; then
            mkdir -p -- "$bak/$(dirname -- "$f")"
            mv -- "$t" "$bak/$f"
            echo "backed up: $t"
        fi
        ln -s -- "$src/$f" "$t"
        echo "linked: $t"
    done
done
