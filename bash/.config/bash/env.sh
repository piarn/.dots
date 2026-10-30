# shellcheck shell=bash
# Loads ~/.config/environment.d/*.conf into this shell, the same files the
# systemd user manager reads. Sourced by .bash_profile (and install.sh).
# Exports DOTS_ENV=1 so shells started from this one skip it.

__dots_load_env() {
    local f line key val name
    for f in "$HOME"/.config/environment.d/*.conf; do
        [ -r "$f" ] || continue
        while IFS= read -r line || [ -n "$line" ]; do
            case $line in '' | '#'*) continue ;; esac
            key=${line%%=*}
            val=${line#*=}
            [[ $key =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
            while [[ $val =~ \$\{([A-Za-z_][A-Za-z0-9_]*)\} ]]; do
                name=${BASH_REMATCH[1]}
                val=${val//"\${$name}"/${!name-}}
            done
            export "$key=$val"
        done <"$f"
    done

    # drop repeats (a re-run, or an inherited PATH), keeping the first
    local dir out=":"
    local IFS=:
    for dir in $PATH; do
        [ -n "$dir" ] && [[ $out != *":$dir:"* ]] && out+="$dir:"
    done
    out=${out#:}
    export PATH=${out%:}
    export DOTS_ENV=1
}
__dots_load_env
unset -f __dots_load_env
