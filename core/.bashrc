# Interactive bash.
[[ $- == *i* ]] || return

HISTSIZE=50000
HISTFILESIZE=100000
HISTCONTROL=ignoreboth:erasedups
shopt -s histappend checkwinsize globstar autocd
# The prompt, as fish's (config.fish), in the bar's look: the clock, the cwd, then
# what applies: git (with the last commit), the project's toolchains, its compose
# containers, the virtualenv, the shell depth when nested, background jobs, the
# last command's time (3 s or more) and its exit codes when one failed; then ✱ on the next line.
# Unlike fish, the clock is when the prompt was drawn (bash can't redraw it on Enter).
# PROMPT_COMMAND reads the exit codes before anything else runs, then appends to
# the history file so every shell sees the others' commands.
PROMPT_COMMAND='__dots_prompt; history -a'
export VIRTUAL_ENV_DISABLE_PROMPT=1
# shells inside shells; tmux.conf drops it, so each pane and foot window starts at 1
case ${DOTS_SH_DEPTH:-} in '' | *[!0-9]*) DOTS_SH_DEPTH=0 ;; esac
export DOTS_SH_DEPTH=$((DOTS_SH_DEPTH + 1))
# PS0 runs as a command starts: its start time in µs, set by the arithmetic
PS0='${__dots_t0:0:$((__dots_t0 = ${EPOCHREALTIME/[.,]/}, 0))}'
__dots_dim='\[\e[38;2;102;102;102m\]' __dots_num='\[\e[38;2;255;255;255m\]'
__dots_acc='\[\e[38;2;147;112;219m\]' __dots_red='\[\e[38;2;255;85;85m\]'
__dots_fg='\[\e[38;2;208;208;208m\]' __dots_bold='\[\e[1m\]' __dots_off='\[\e[0m\]'
# Text from outside (the cwd, branch names) goes in __dots_v and PS1 refers to it,
# so prompt expansion never runs a $(...) or \ in a name.
__dots_t() { __dots_v+=("$1"); __dots_s+="\${__dots_v[$((${#__dots_v[@]} - 1))]}"; }
# a reading as on the bar: digits white, the rest in the accent ("12s", "14:03:22")
__dots_nu() {
    local s=$1
    while [ -n "$s" ]; do
        if [[ $s =~ ^[0-9.]+ ]]; then __dots_s+=$__dots_num; else [[ $s =~ ^[^0-9.]+ ]]; __dots_s+=$__dots_acc; fi
        __dots_t "${BASH_REMATCH[0]}"
        s=${s:${#BASH_REMATCH[0]}}
    done
    __dots_s+=$__dots_off
}
# the cwd: only its own name, white and bold ("backend"); ~ at home, / at the root
__dots_pwd() {
    local d=${PWD##*/}
    [ "$PWD" = "$HOME" ] && d='~'
    [ "$PWD" = / ] && d=/
    __dots_s+=$__dots_num$__dots_bold
    __dots_t "$d"
    __dots_s+=$__dots_off
}
# git: rev-parse (nothing outside a repo) and status; stashes and the operation in
# progress read from the git dir
__dots_git() {
    local gd cd l branch oid ahead=0 behind=0 changed= staged= untracked= op= stash=0 s
    { read -r gd && read -r cd; } < <(command git rev-parse --git-dir --git-common-dir 2>/dev/null) || return
    while IFS= read -r l; do
        case $l in
        '# branch.head '*) branch=${l#'# branch.head '} ;;
        '# branch.oid '*) oid=${l#'# branch.oid '} oid=${oid:0:7} ;;
        '# branch.ab '*) [[ $l =~ \+([0-9]+)\ -([0-9]+) ]] && ahead=${BASH_REMATCH[1]} behind=${BASH_REMATCH[2]} ;;
        '? '*) untracked='?' ;;
        [12u]' '*)
            [ "${l:2:1}" = . ] || staged=+
            [ "${l:3:1}" = . ] || changed='*'
            ;;
        esac
    done < <(command git --no-optional-locks status --porcelain=v2 --branch 2>/dev/null)
    # the last commit's short hash after the branch (none before the first commit)
    [[ $oid == '('* ]] && oid=
    [ "$branch" = '(detached)' ] && branch=$oid oid=
    if [ -d "$gd/rebase-merge" ] || [ -d "$gd/rebase-apply" ]; then op=rebase
    elif [ -f "$gd/MERGE_HEAD" ]; then op=merge
    elif [ -f "$gd/CHERRY_PICK_HEAD" ]; then op=cherry-pick
    elif [ -f "$gd/REVERT_HEAD" ]; then op=revert
    elif [ -f "$gd/BISECT_LOG" ]; then op=bisect
    fi
    if [ -f "$cd/logs/refs/stash" ]; then mapfile -t s <"$cd/logs/refs/stash"; stash=${#s[@]}; fi
    __dots_s+="  ${__dots_dim}git $__dots_acc"
    __dots_t "$branch"
    __dots_s+="$__dots_num$changed$staged$untracked"
    [ -n "$oid" ] && __dots_s+="\[\e[38;2;138;138;138m\] $oid"
    ((ahead > 0)) && { __dots_s+=' '; __dots_nu "↑$ahead"; }
    ((behind > 0)) && { __dots_s+=' '; __dots_nu "↓$behind"; }
    ((stash > 0)) && { __dots_s+="$__dots_dim stash "; __dots_nu "$stash"; }
    [ -n "$op" ] && __dots_s+="$__dots_red $op"
    __dots_s+=$__dots_off
}
# The project's toolchains ("go 1.27.4"): from the nearest directory up from the
# cwd with go.mod, package.json or Cargo.toml, the version of the binary on PATH
# (mise's). Asked once per binary and project, then cached.
declare -A __dots_ver
__dots_tools() {
    local d=$PWD x n b p v
    while :; do
        local t=()
        [ -f "$d/go.mod" ] && t+=(go:go)
        [ -f "$d/package.json" ] && t+=(node:node)
        [ -f "$d/Cargo.toml" ] && t+=(rust:rustc)
        if ((${#t[@]})); then
            for x in "${t[@]}"; do
                n=${x%:*} b=${x#*:}
                p=$(type -P "$b") || continue
                if [ -z "${__dots_ver["$p $d"]+set}" ]; then
                    v=$("$p" $([ "$b" = go ] && echo version || echo --version) 2>/dev/null)
                    [[ $v =~ [0-9]+\.[0-9]+(\.[0-9]+)? ]] && v=${BASH_REMATCH[0]} || v=
                    __dots_ver["$p $d"]=$v
                fi
                v=${__dots_ver["$p $d"]}
                [ -n "$v" ] && { __dots_s+="  $__dots_dim$n "; __dots_nu "$v"; }
            done
            return
        fi
        [ "$d" = / ] && return
        d=${d%/*} d=${d:-/}
    done
}
# Containers of the compose project the cwd is in, as fish's: "ctr 2/3", red when
# some aren't running; counted in the background (shared with fish's cache).
__dots_ctr() {
    command -v podman >/dev/null || return
    local d=$PWD f= n name cache r t
    while [ -z "$f" ]; do
        for n in compose.yaml compose.yml docker-compose.yaml docker-compose.yml; do
            [ -f "$d/$n" ] && { f=$d/$n; break; }
        done
        [ -n "$f" ] && break
        [ "$d" = / ] && return
        d=${d%/*} d=${d:-/}
    done
    name=$(sed -n "s/^name:[[:space:]]*[\"']\{0,1\}\([A-Za-z0-9_.-]*\).*/\1/p" "$f" | head -n 1)
    if [ -z "$name" ]; then name=${d##*/} name=${name,,} name=${name//[!a-z0-9_-]/}; fi
    cache=${XDG_RUNTIME_DIR:-/tmp}/dots-prompt-ctr-$name
    if [ ! -f "$cache" ] || (($(printf '%(%s)T' -1) - $(stat -c %Y "$cache") >= 5)); then
        touch "$cache"
        setsid -f sh -c 'podman ps -a --filter "label=com.docker.compose.project=$1" --format "{{.State}}" 2>/dev/null |
            awk "{ t++ } /^running\$/ { r++ } END { print r + 0, t + 0 }" >"$2.tmp" && mv "$2.tmp" "$2"' sh "$name" "$cache" >/dev/null 2>&1
    fi
    read -r r t <"$cache" 2>/dev/null || return
    ((t > 0)) 2>/dev/null || return
    __dots_s+="  ${__dots_dim}ctr "
    if ((r < t)); then __dots_s+="$__dots_red$r/$t$__dots_off"; else __dots_nu "$r/$t"; fi
}
__dots_prompt() {
    # first, before any command here changes them
    local codes=("${PIPESTATUS[@]}") c sep= s
    __dots_v=() __dots_s=
    __dots_nu "$(printf '%(%H:%M:%S)T' -1)"
    __dots_s+='  '
    __dots_pwd
    __dots_git
    __dots_tools
    __dots_ctr
    [ -n "${VIRTUAL_ENV:-}" ] && { __dots_s+="  ${__dots_dim}py $__dots_acc"; __dots_t "${VIRTUAL_ENV##*/}"; __dots_s+=$__dots_off; }
    ((DOTS_SH_DEPTH > 1)) && { __dots_s+="  ${__dots_dim}sh "; __dots_nu "$DOTS_SH_DEPTH"; }
    local j
    j=$(jobs -p)
    [ -n "$j" ] && { __dots_s+="  ${__dots_dim}jobs "; __dots_nu "$(printf '%s\n' "$j" | wc -l)"; }
    if [ -n "${__dots_t0:-}" ]; then
        s=$(((${EPOCHREALTIME/[.,]/} - __dots_t0) / 1000000))
        unset __dots_t0
        if ((s >= 3)); then
            __dots_s+="  ${__dots_dim}took "
            if ((s < 60)); then __dots_nu "${s}s"
            elif ((s < 3600)); then __dots_nu "$(printf '%dm%02ds' $((s / 60)) $((s % 60)))"
            else __dots_nu "$(printf '%dh%02dm' $((s / 3600)) $((s % 3600 / 60)))"
            fi
        fi
    fi
    if [[ " ${codes[*]} " == *[!\ 0]* ]]; then
        __dots_s+="  ${__dots_dim}exit "
        for c in "${codes[@]}"; do
            ((c > 128)) && s=$(kill -l $((c - 128)) 2>/dev/null) && c=SIG$s
            __dots_s+="$__dots_acc$sep$__dots_red$c"
            sep='|'
        done
        __dots_s+=$__dots_off
    fi
    # a heavy asterisk, in the accent; red for root
    local c=$__dots_acc
    ((EUID == 0)) && c=$__dots_red
    PS1="$__dots_s\n$c✱$__dots_off "
}

# As in fish: eza and bat for ls and cat when there (bash has no abbreviations).
if command -v eza >/dev/null; then
    alias ls='eza --group-directories-first' ll='eza -l --group-directories-first --git' la='eza -la --group-directories-first --git' tree='eza --tree --group-directories-first'
else
    alias ls='ls --color=auto' ll='ls -lh --color=auto' la='ls -lAh --color=auto'
fi
command -v bat >/dev/null && alias cat='bat --paging=never --style=plain'
alias grep='grep --color=auto' v=nvim g=git
alias mon='tio --auto-connect latest' podman-tui='podman-api podman-tui' trivy='podman-api trivy'

# Ctrl-R history, Ctrl-T files, Alt-C directories.
command -v fzf >/dev/null && eval "$(fzf --bash)"
command -v rg >/dev/null && export FZF_DEFAULT_COMMAND='rg --files --hidden -g "!.git"'
# Ctrl-T files and Alt-C folders from fd (hidden ones too, not caches or mise's
# languages), previewed (~/.local/bin/preview)
export FZF_CTRL_T_COMMAND='fd --type f --hidden --follow --exclude .git --exclude .cache --exclude .mise' FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git --exclude .cache --exclude .mise'
export FZF_CTRL_T_OPTS='--preview "preview {}"' FZF_ALT_C_OPTS='--preview "preview {}"'

command -v mise >/dev/null && eval "$(mise activate bash)"
command -v zoxide >/dev/null && eval "$(zoxide init bash --cmd cd)"
