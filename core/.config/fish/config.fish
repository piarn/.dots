# fish, the login shell. Scripts stay POSIX sh or bash.

# Any fish started outside the desktop (ssh logins and `ssh host cmd`, tty2): the
# environment from ~/.config/env (POSIX sh, shared with sway-session and bash), read
# through sh: no bass. The desktop session has it already, so foot, tmux and the
# fish inside them inherit it.
if not set -q MISE_DATA_DIR
    for kv in (sh -c '. "$HOME/.config/env" && env -0' | string split0)
        set -l n (string split -m1 = -- $kv)
        contains -- $n[1] PWD OLDPWD SHLVL _; and continue
        if string match -q -- '*PATH' $n[1]
            set -gx $n[1] (string split : -- $n[2])
        else
            set -gx $n[1] $n[2]
        end
    end
end

status is-interactive; or return

set -g fish_greeting

# The prompt, in the bar's look (sway-status): labels dim, digits white, units and
# punctuation in the accent, names in the accent, red only for trouble. Two lines:
#   14:03:22  dots  git main*+? 6cddf22 ↑2 ↓1 stash 1 rebase  go 1.27.4  ctr 2/3  py .venv  sh 2  jobs 1  took 12s  exit 0|1
#   ✱
# The clock, the cwd, then only what applies, two spaces apart: git (* changed,
# + staged, ? untracked, the last commit, ahead/behind, stashes, an operation in
# progress in red), the project's toolchains, its compose containers, the
# virtualenv, the shell depth when nested, background jobs, the last command's time
# (3 s or more) and its exit codes when one failed (a pipeline's each, a signal by
# name).
# On Enter the prompt is drawn again (fish_transient_prompt), so the clock left in
# scrollback is when the command ran. bash's prompt (.bashrc) is the same.
set -g fish_transient_prompt 1
set -gx VIRTUAL_ENV_DISABLE_PROMPT 1
# shells inside shells; tmux.conf drops it, so each pane and foot window starts at 1
string match -qr -- '^\d+$' "$DOTS_SH_DEPTH"; or set -gx DOTS_SH_DEPTH 0
set -gx DOTS_SH_DEPTH (math $DOTS_SH_DEPTH + 1)

# a reading as on the bar: digits white, the rest in the accent ("12s", "14:03:22")
function __dots_nu
    for part in (string match -ar -- '[0-9.]+|[^0-9.]+' $argv[1])
        if string match -qr -- '^[0-9.]' $part
            set_color ffffff
        else
            set_color 9370db
        end
        printf %s $part
    end
    set_color normal
end

# the cwd: only its own name, white and bold ("backend"); ~ at home, / at the root
function __dots_pwd
    set -l d (path basename -- $PWD)
    test "$PWD" = "$HOME"; and set d '~'
    test "$PWD" = /; and set d /
    set_color --bold ffffff
    printf %s $d
    set_color normal
end

# git: two calls, rev-parse (nothing outside a repo) and status; stashes and the
# operation in progress read from the git dir
function __dots_git
    set -l dirs (command git rev-parse --git-dir --git-common-dir 2>/dev/null); or return
    set -l branch
    set -l oid
    set -l ahead 0
    set -l behind 0
    set -l marks
    set -l changed
    set -l staged
    set -l untracked
    for l in (command git --no-optional-locks status --porcelain=v2 --branch 2>/dev/null)
        switch $l
            case '# branch.head *'
                set branch (string sub -s 15 -- $l)
            case '# branch.oid *'
                set oid (string sub -s 14 -l 7 -- $l)
            case '# branch.ab *'
                set -l ab (string match -r -- '\+(\d+) -(\d+)' $l)
                set ahead $ab[2]
                set behind $ab[3]
            case '? *'
                set untracked '?'
            case '1 *' '2 *' 'u *'
                test (string sub -s 3 -l 1 -- $l) != .; and set staged +
                test (string sub -s 4 -l 1 -- $l) != .; and set changed '*'
        end
    end
    # the last commit's short hash after the branch (none before the first commit)
    string match -q -- '(*' $oid; and set oid
    test "$branch" = '(detached)'; and set branch $oid; and set oid
    set -l op
    if test -d $dirs[1]/rebase-merge; or test -d $dirs[1]/rebase-apply
        set op rebase
    else if test -f $dirs[1]/MERGE_HEAD
        set op merge
    else if test -f $dirs[1]/CHERRY_PICK_HEAD
        set op cherry-pick
    else if test -f $dirs[1]/REVERT_HEAD
        set op revert
    else if test -f $dirs[1]/BISECT_LOG
        set op bisect
    end
    set -l stash 0
    test -f $dirs[2]/logs/refs/stash; and set stash (count <$dirs[2]/logs/refs/stash)

    set_color 666666
    printf 'git '
    set_color 9370db
    printf %s $branch
    set_color ffffff
    printf %s $changed $staged $untracked
    if test -n "$oid"
        set_color 8a8a8a
        printf ' %s' $oid
    end
    test "$ahead" -gt 0; and printf ' ' && __dots_nu "↑$ahead"
    test "$behind" -gt 0; and printf ' ' && __dots_nu "↓$behind"
    if test $stash -gt 0
        set_color 666666
        printf ' stash '
        __dots_nu $stash
    end
    if test -n "$op"
        set_color ff5555
        printf ' %s' $op
    end
    set_color normal
end

# The project's toolchains, one segment each ("go 1.27.4"): from the nearest
# directory up from the cwd with go.mod, package.json or Cargo.toml, the version
# of the binary on PATH (mise's). Asked once per binary and project, then cached.
set -g __dots_ver_keys
set -g __dots_ver_vals
function __dots_ver --argument-names bin dir
    set -l p (command -s $bin); or return
    set -l i (contains -i -- "$p $dir" $__dots_ver_keys)
    if test -n "$i"
        echo $__dots_ver_vals[$i]
        return
    end
    set -l v
    switch $bin
        case go
            set v (string match -rg -- '^go version go(\S+)' (command $p version 2>/dev/null))
        case node
            set v (string match -rg -- '^v(\S+)' (command $p --version 2>/dev/null))
        case rustc
            set v (string match -r -- '\d+\.\d+\.\d+' (command $p --version 2>/dev/null))
    end
    set -a __dots_ver_keys "$p $dir"
    set -a __dots_ver_vals "$v"
    echo $v
end
function __dots_tools
    set -l d $PWD
    while true
        set -l t
        test -f $d/go.mod; and set -a t go:go
        test -f $d/package.json; and set -a t node:node
        test -f $d/Cargo.toml; and set -a t rust:rustc
        if set -q t[1]
            for x in $t
                set -l nb (string split : -- $x)
                set -l v (__dots_ver $nb[2] $d)
                test -n "$v"; or continue
                set_color 666666
                printf '%s ' $nb[1]
                __dots_nu $v
                echo
            end
            return
        end
        test $d = /; and return
        set d (path dirname -- $d)
    end
end

# Containers of the compose project the cwd is in (compose.yaml up from it):
# "ctr 2/3", running of all; red when some aren't running. podman is slow for a
# prompt, so it runs in the background every 5 s at most and the prompt shows the
# last count it wrote; nothing until the first count is in.
function __dots_ctr
    command -q podman; or return
    set -l d $PWD
    set -l f
    while test -z "$f"
        for n in compose.yaml compose.yml docker-compose.yaml docker-compose.yml
            if test -f $d/$n
                set f $d/$n
                break
            end
        end
        test -z "$f"; and test $d = /; and return
        test -z "$f"; and set d (path dirname -- $d)
    end
    # the project: the file's name:, else the directory's name as compose makes it
    set -l name (string match -rg -- '^name:\s*["\']?([A-Za-z0-9_.-]+)' <$f)[1]
    test -n "$name"; or set name (string lower -- (path basename -- $d) | string replace -ar -- '[^a-z0-9_-]' '')
    set -l cache (set -q XDG_RUNTIME_DIR; and echo $XDG_RUNTIME_DIR; or echo /tmp)/dots-prompt-ctr-$name
    if not test -f $cache; or test (math (date +%s) - (path mtime -- $cache)) -ge 5
        touch $cache
        setsid -f sh -c 'podman ps -a --filter "label=com.docker.compose.project=$1" --format "{{.State}}" 2>/dev/null |
            awk "{ t++ } /^running\$/ { r++ } END { print r + 0, t + 0 }" >"$2.tmp" && mv "$2.tmp" "$2"' sh $name $cache >/dev/null 2>&1
    end
    read -l r t <$cache; or return
    test "$t" -gt 0 2>/dev/null; or return
    set_color 666666
    printf 'ctr '
    if test $r -lt $t
        set_color ff5555
        printf %s/%s $r $t
        set_color normal
    else
        __dots_nu $r/$t
    end
end

# a label and a value in the accent: "py .venv"
function __dots_lv
    set_color 666666
    printf '%s ' $argv[1]
    set_color 9370db
    printf %s $argv[2]
    set_color normal
end

# 12s, 2m05s, 1h02m
function __dots_took --argument-names ms
    set -l s (math --scale 0 "floor($ms / 1000)")
    set_color 666666
    printf 'took '
    if test $s -lt 60
        __dots_nu {$s}s
    else if test $s -lt 3600
        __dots_nu (printf '%dm%02ds' (math --scale 0 "floor($s / 60)") (math $s % 60))
    else
        __dots_nu (printf '%dh%02dm' (math --scale 0 "floor($s / 3600)") (math --scale 0 "floor($s % 3600 / 60)"))
    end
end

# "exit 1", "exit 0|1", "exit SIGINT": the codes red, the pipes in the accent
function __dots_exit
    string match -qv -- 0 $argv; or return
    set_color 666666
    printf 'exit '
    set -l sep
    for c in $argv
        set_color 9370db
        printf %s $sep
        set_color ff5555
        printf %s (fish_status_to_signal $c)
        set sep '|'
    end
    set_color normal
end

function fish_prompt
    # first, before any command here changes them
    set -l codes $pipestatus
    set -l ms $CMD_DURATION
    set -l line (__dots_nu (date +%H:%M:%S)) (__dots_pwd) (__dots_git) (__dots_tools) (__dots_ctr)
    set -q VIRTUAL_ENV; and set -a line (__dots_lv py (path basename -- $VIRTUAL_ENV))
    test "$DOTS_SH_DEPTH" -gt 1; and set -a line (set_color 666666; printf 'sh '; __dots_nu $DOTS_SH_DEPTH)
    set -l jobs (count (jobs -p))
    test $jobs -gt 0; and set -a line (set_color 666666; printf 'jobs '; __dots_nu $jobs)
    test "$ms" -ge 3000 2>/dev/null; and set -a line (__dots_took $ms)
    set -a line (__dots_exit $codes)
    string join '  ' -- $line
    # a heavy asterisk, in the accent; red for root
    fish_is_root_user; and set_color ff5555; or set_color 9370db
    printf '✱'
    set_color normal
    printf ' '
end

# The newer tools are the everyday ones; coreutils stays for scripts. ls and cat
# are aliases (flags mostly carry over), grep/find/du/ps/df/dig/diff abbreviations
# that expand as typed (their flags differ). `command grep` etc. reach the originals.
if command -q eza
    alias ls 'eza --group-directories-first'
    alias ll 'eza -l --group-directories-first --git'
    alias la 'eza -la --group-directories-first --git'
    alias tree 'eza --tree --group-directories-first'
end
command -q bat; and alias cat 'bat --paging=never --style=plain'
command -q rg; and abbr -a grep rg
command -q fd; and abbr -a find fd
command -q dust; and abbr -a du dust
command -q procs; and abbr -a ps procs
command -q duf; and abbr -a df duf
command -q doggo; and abbr -a dig doggo
command -q difft; and abbr -a diff difft
alias v nvim
alias g git
# A command that ran 10 s or more rings the bell when it ends: in tmux that marks
# its window and sends a notification, unless it's the window you're on.
function __dots_long_command_bell --on-event fish_postexec
    test $CMD_DURATION -ge 10000; and set -q TMUX; and printf '\a'
end
# Embedded: mon opens the newest serial port (and the next one plugged in);
# flash expands to probe-rs run --chip, then the chip and the ELF
abbr -a mon tio --auto-connect latest
abbr -a flash probe-rs run --chip
# podman's API socket started on demand (podman-api) for the TUI and image scans
alias podman-tui 'podman-api podman-tui'
alias trivy 'podman-api trivy'

# Ctrl-R history, Ctrl-T files, Alt-C directories.
command -q rg; and set -gx FZF_DEFAULT_COMMAND 'rg --files --hidden -g "!.git"'
# Ctrl-T files and Alt-C folders from fd (hidden ones too, not caches or mise's
# languages), previewed (~/.local/bin/preview)
set -gx FZF_CTRL_T_COMMAND 'fd --type f --hidden --follow --exclude .git --exclude .cache --exclude .mise'
set -gx FZF_ALT_C_COMMAND 'fd --type d --hidden --follow --exclude .git --exclude .cache --exclude .mise'
set -gx FZF_CTRL_T_OPTS '--preview "preview {}"'
set -gx FZF_ALT_C_OPTS '--preview "preview {}"'
command -q fzf; and fzf --fish | source

command -q mise; and mise activate fish | source
# cd also jumps to frecent directories (cd proj), cdi picks one with fzf
command -q zoxide; and zoxide init fish --cmd cd | source
command -q zoxide; and zoxide init fish | source
# `zoxide <dir>` jumps there instead of erroring; subcommands still go to zoxide
function zoxide --wraps=zoxide
    if test (count $argv) -ge 1; and test -d "$argv[1]"
        __zoxide_z $argv
    else
        command zoxide $argv
    end
end
