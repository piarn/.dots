# .dotfiles

The terminal side of this machine, kept small for now: **tmux** and
**nvim**, plus the bash, environment and toolchain plumbing they need.
Gentoo only. The desktop (sway, foot, quickshell, ...) will live in a
separate `~/.rice` repo, layered on top.

Each top-level directory is a package whose contents mirror `$HOME`:
`install.sh` symlinks every file into place (directories are created, never
linked). Anything already at a target is moved to
`~/.local/state/dotfiles/backup/<timestamp>/` first, so nothing is lost.

| Package | What |
| --- | --- |
| `bash` | `.bash_profile` (loads the environment, starts sway on tty1), `.bashrc` |
| `env` | `~/.config/environment.d`: EDITOR, PAGER, MANPAGER (nvim), PATH |
| `git` | `~/.config/git`: config, global ignore and attributes |
| `langs` | `~/.langs` locations for every toolchain, and mise's global toolchains |
| `tmux` | `~/.config/tmux/tmux.conf` |
| `nvim` | `~/.config/nvim` |
| `scripts` | `~/.local/bin`: `dots`, `tmux-sessionizer` |

## Setup

```
git clone <repo> ~/.dotfiles
~/.dotfiles/install.sh
```

What it does, in order (every step skips what's already done):

1. **Preflight** (read-only): Gentoo, sudo, git, curl, github.com reachable.
2. **Packages**: copies `.bootstrap/portage/sets/dotfiles` to
   `/etc/portage/sets/` and runs `emerge --noreplace @dotfiles` inside a
   snapper pre/post pair (emerge still asks first). World records
   `@dotfiles` rather than each package, so removing a line from the set
   and running `emerge --depclean` uninstalls it.
3. **mise** from its GitHub release into `~/.local/bin`, pinned in
   `install.sh` `RELEASES` (`./install.sh --outdated` shows newer tags).
4. **Links** every package; removes links left dangling by deleted files.
5. **Toolchains**: `mise install` (node, go, python, uv) into `~/.langs/mise`.
6. **nvim**: plugins, treesitter parsers and language servers, headless.
7. **Reload** a running tmux server.

```
dots doctor     # read-only check: packages, links, mise, tmux config freshness
dots link       # links + mise only, no sudo
dots update     # git pull --ff-only, then link
dots reload     # re-source tmux.conf in the running server
dots edit       # open this repo in nvim
```

## Environment

`~/.config/environment.d/*.conf` is the one place for environment variables.
The systemd user manager reads it for services, and `.bash_profile` reads
the same files (`~/.config/bash/env.sh`) for the login shell that starts
sway, so every terminal inherits it. Format: `KEY=VALUE`, `${VAR}` expands,
no quotes. Changes apply at the next login.

## Toolchains

Everything a language installs lives under `~/.langs`, never in `~`
itself. The locations are in `langs/.config/environment.d/20-langs.conf`:

| `~/.langs/…` | What |
| --- | --- |
| `mise/` | the toolchains: node, go, python, uv (`langs/.config/mise/config.toml`), plus whatever a project's `mise.toml` pins |
| `go/` | `GOPATH`: modules, `go install` binaries |
| `cargo/`, `rustup/` | Rust, if installed (`mise use -g rust`) |
| `uv/`, `python/` | uv's Pythons and tools; `pip --user` |

`mise use node@22` in a project pins a version there; `cd`-ing in switches
to it. `dots doctor` warns about toolchain directories that end up in `~`.

## tmux

Prefix is **Ctrl-a**. `prefix ?` lists every key.

| Key | Does |
| --- | --- |
| `prefix \|` / `prefix -` | split side by side / stacked, in the same directory |
| `Alt-h/j/k/l` | move between panes **and nvim windows** (no prefix) |
| `prefix H/J/K/L` | resize (repeatable) |
| `Alt-1..9`, `Alt-n/p` | window by number, next/previous |
| `prefix f` | pick a project and switch to its session (`tmux-sessionizer`) |
| `prefix s` | tree of sessions and windows |
| `prefix BSpace` | back to the previous session |
| `prefix t` | floating shell in the current directory |
| `prefix z` | zoom pane |
| `prefix v` | copy mode (vi: `v` select, `y` copy to the clipboard) |
| `prefix r` | reload tmux.conf |

Projects for `prefix f` are looked for in `~/src`, `~/work` and `~/projects`
(change with `TMUX_PROJECT_ROOTS`). One session per project, created on
first use. Machine-specific settings: `~/.config/tmux/local.conf`.

## nvim

Neovim 0.11 (Gentoo stable). Leader is **Space**: press it and wait, and
which-key lists what follows. Plugins are pinned in `lazy-lock.json`
(created on first run; commit it). `:Lazy update` moves them forward.

| Key | Does |
| --- | --- |
| `Space Space` / `Space /` / `Space ,` | find file / grep project / buffers |
| `Space f…` `Space s…` | find (recent, config, dotfiles) / search (help, keymaps, symbols, diagnostics) |
| `-` / `Space e` | file browser as a buffer (oil): edit lines and `:w` to rename, delete or create |
| `gd` `gy` `K` | definition / type / hover |
| `grn` `gra` `grr` `gri` | rename / code action / references / implementation (built in) |
| `]d` `[d`, `Space x d` | next/previous diagnostic, show the line's diagnostic |
| `Space c f`, `Space u f` | format, toggle format-on-save (on by default) |
| `]h` `[h`, `Space h…` | git hunks: next/previous, stage, reset, preview, blame |
| `s` / `S` | jump anywhere (flash) / select a syntax node |
| `gsa` `gsd` `gsr` | surround add / delete / replace |
| `af` `ac` `aa` `aq` `ab` | text objects: function, class, argument, quotes, brackets |
| `gcc`, `gc` | comment line / selection |
| `Space t t` | terminal below; `Esc Esc` leaves terminal mode |

Languages are one list, `lua/config/tools.lua`: servers (lua, bash, C/C++,
python; go once `go` is on PATH), formatters and parsers. Add an entry and
run `dots install`; mason installs into nvim's data directory.

Built for startup speed: nvim's own LSP client starts servers (mason only
installs them), and every plugin loads on the key, command or event that
needs it. `nvim` alone starts in ~18 ms; opening a file costs ~50 ms (lua)
to ~100 ms (bash), most of it treesitter compiling that language's
highlight queries, once per session. Check with
`nvim --startuptime /tmp/st.log <file> +qa`.

## git

Your name and email aren't in the repo. Put them in
`~/.config/git/local`, which `~/.config/git/config` includes:

```
[user]
	name = Your Name
	email = you@example.com
```

Aliases: `st`, `co` (switch), `br`, `lg` (graph log), `last`, `amend`
(no edit), `undo` (soft reset of the last commit, keeps the changes),
`unstage`. Pulls rebase and autostash, pushes set the upstream, and merge
conflicts show the base too (zdiff3).

## Adding a package

```
mkdir -p newtool/.config/newtool      # files mirror their path under ~
```

Add `newtool` to `PACKAGES` in `install.sh`, and any Gentoo package it needs
to `.bootstrap/portage/sets/dotfiles`. Then run `dots install`.
