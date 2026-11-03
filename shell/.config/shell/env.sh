# shellcheck shell=sh
# Loads ~/.config/environment.d/*.conf into this shell, the same files the
# systemd user manager reads where there is one. Sourced by bash, zsh and
# install.sh, so it stays POSIX and starts no process.
# Exports DOTS_ENV=1 so shells started from this one skip it.

__dots_load_env() {
    [ -z "${ZSH_VERSION:-}" ] || emulate -L sh
    __f='' __line='' __key='' __val='' __out='' __name='' __rest='' __sub=''
    for __f in "$HOME"/.config/environment.d/*.conf; do
        [ -r "$__f" ] || continue
        while IFS= read -r __line || [ -n "$__line" ]; do
            case $__line in '' | '#'*) continue ;; esac
            __key=${__line%%=*}
            __val=${__line#*=}
            case $__key in '' | [0-9]* | *[!A-Za-z0-9_]*) continue ;; esac
            # expand ${VAR}, and nothing else: values are not shell code
            __out=''
            while :; do
                case $__val in
                    *'${'*'}'*)
                        __out=$__out${__val%%'${'*}
                        __rest=${__val#*'${'}
                        __name=${__rest%%'}'*}
                        __val=${__rest#*'}'}
                        case $__name in '' | [0-9]* | *[!A-Za-z0-9_]*) __sub='' ;; *) eval "__sub=\${$__name-}" ;; esac
                        __out=$__out$__sub
                        ;;
                    *)
                        __out=$__out$__val
                        break
                        ;;
                esac
            done
            export "$__key=$__out"
        done <"$__f"
    done

    # drop repeats (a re-run, or an inherited PATH), keeping the first
    __rest=$PATH:
    __out=:
    while [ -n "$__rest" ]; do
        __name=${__rest%%:*}
        __rest=${__rest#*:}
        [ -n "$__name" ] || continue
        case $__out in *":$__name:"*) ;; *) __out=$__out$__name: ;; esac
    done
    __out=${__out#:}
    export PATH="${__out%:}"
    export DOTS_ENV=1
    unset __f __line __key __val __out __name __rest __sub
}
__dots_load_env
unset -f __dots_load_env
