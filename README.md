# .dotfiles

The terminal side of any machine: **tmux** and **nvim**, plus the shell, environment,
toolchains and theme they need. It works on Linux, macOS and WSL, under any desktop
environment and in any terminal. The sway desktop lives in a separate `~/.rice` repo,
layered on top, and is optional.

Each top-level directory is a package whose contents mirror `$HOME`:
`install.sh` symlinks every file into place (directories are created, never
linked). Anything already at a target is moved to
`~/.local/state/dotfiles/backup/<timestamp>/` first, so nothing is lost.

| Package | What |
| --- | --- |
| `shell` | `~/.config/shell`: `env.sh` (loads the environment), `rc.sh` (what bash and zsh share) |
| `bash` | `.bash_profile`, `.bashrc` |
| `zsh` | `.zprofile`, `.zshrc`, for a Mac or wherever zsh is the default |
| `env` | `~/.config/environment.d`: EDITOR, PAGER, MANPAGER (nvim), PATH |
| `git` | `~/.config/git`: config, global ignore and attributes |
| `ssh` | `~/.ssh/config`: only includes `~/.ssh/config.local`, which is yours |
| `langs` | `~/.langs` locations, and the pinned tools and toolchains in `~/.config/mise` |
| `theme` | Catppuccin Mocha for tmux, bat, btop, yazi and fzf |
| `tmux` | `~/.config/tmux`: tmux.conf, local plugins and scripts |
| `nvim` | `~/.config/nvim` |
| `scripts` | `~/.local/bin`: `dots`, `browser` |

## Setup

```
git clone <repo> ~/.dotfiles
~/.dotfiles/install.sh              # terminal only: any desktop, any terminal
~/.dotfiles/install.sh desktop      # terminal, then ~/.rice's sway desktop (Linux only)
```

| Option | Does |
| --- | --- |
| `--with net,debug,containers,media` | Add optional tool groups |
| `--no-sudo` | Nothing system-wide, for a managed machine: pinned tools still install, system packages are only reported |
| `--no-toolchains` | Skip node, go, python and friends |
| `--dry-run` | Show the plan, change nothing |

The profile and these choices are remembered in `~/.config/dots/install.conf`, so a
plain re-run or `dots install` does the same again. Tools only: the shell itself
isn't changed, so run `chsh` if you want a different default.

What it does, in order (every step skips what's already done):

1. **Preflight** (read-only): the platform, its package manager, github.com reachable.
2. **System packages** from `.bootstrap/packages.tsv`, with whichever manager the
   machine has.
3. **mise** from its pinned GitHub release into `~/.local/bin`.
4. **Links** every package; removes links left dangling by deleted files.
5. **Pinned tools**: see below.
6. **Toolchains**: `mise install` into `~/.langs/mise`.
7. **tmux plugins** at their pinned commits (`tmux/plugins.lock`).
8. **nvim**: plugins from `lazy-lock.json`, treesitter parsers and language servers.
9. **Theme extras**, a reload of a running tmux server, then the desktop if asked for.

```
dots doctor     # read-only check: packages, pins, links, tmux config freshness
dots link       # links + pinned tools, no sudo. Run this after changing a pin
dots update     # git pull --ff-only, then link
dots upgrade    # upgrade the whole system with its package manager
dots reload     # re-source tmux.conf in the running server
dots edit       # open this repo in nvim
```

## Platforms

`.bootstrap/test/distros.sh` runs the real installer in containers, as an ordinary
user. Last run 2026-11-01:

| Platform | Terminal | How it was checked |
| --- | --- | --- |
| Gentoo | yes | This machine |
| Debian 13, Ubuntu 26.04, Fedora, Arch, openSUSE Tumbleweed | yes | Containers, with sudo |
| Ubuntu 24.04 | yes | Containers, with sudo, without sudo, and a full toolchain and nvim run |
| Debian 12 | yes | Container, without sudo |
| CachyOS, Manjaro and other Arch relatives | Expected | Same path as Arch, not run |
| WSL | Expected | Same path as its distro, plus the Windows browser opener; not run |
| macOS | Expected | Not run: needs a Mac. Syntax and logic are written for its bash 3.2 and BSD tools |

An unknown or immutable distro gets `PM=none`: the pinned tools still install, and
system packages are reported as missing.

## Pinned versions

The same versions everywhere, so a distro's upgrade can't change your tools:

| What | Pinned in | To change it |
| --- | --- | --- |
| nvim, tmux, fzf, ripgrep, fd, jq, yq, yazi, zoxide, btop, bat, ouch, dust | `langs/.config/mise/conf.d/tools.toml` | Edit, then `dots link` |
| node, go, python, uv, lua, golangci-lint, grpcurl, dlv, sesh | `langs/.config/mise/config.toml` | Edit, then `mise install` |
| mise | `RELEASES` in `install.sh` (`dots outdated` shows newer tags), with each platform's sha256 from the release's `SHASUMS256.txt` | Edit tag and hashes, then `dots link` |
| nvim plugins | `nvim/.config/nvim/lazy-lock.json` | `:Lazy update`, commit the file |
| Language servers and formatters | `versions` in `nvim/.config/nvim/lua/config/tools.lua` | Edit, then `:MasonInstall name@version` |
| tmux plugins | `tmux/plugins.lock` | Edit, then `dots install` |
| yazi flavor | `theme/yazi-package.toml` | Edit, then `ya pkg install` |

The pinned commands are linked straight into `~/.local/bin`, which is first on PATH,
because mise's shims would add a process to each start of nvim or rg. `dots doctor`
fails if one isn't linked or won't run. A project's own `mise.toml` still applies to
its toolchains through the shims, but not to these commands.

**What can't be pinned:** `.bootstrap/packages.tsv`, meaning git, curl, unzip, make,
python3, diffutils, poppler and the optional `net`, `debug`, `containers` and `media`
groups. mise has no build of these, so they stay at whatever the distro ships.

## Environment

`~/.config/environment.d/*.conf` is the one place for environment variables.
The systemd user manager reads it for services where there is one, and bash and zsh
read the same files (`~/.config/shell/env.sh`), so every terminal gets it on any
system. Format: `KEY=VALUE`, `${VAR}` expands, no quotes. Changes apply at the next
login.

`~/.config/shell/profile.d/*.sh` runs at login. It's empty here; `~/.rice` adds its
tty1 sway launch there, so a terminal-only machine never tries to start a desktop.

`~/.config/shell/local.sh` is this machine's own interactive setup, never in the repo
(like `~/.config/tmux/local.conf` and `~/.config/git/local`). When an installer
appends to `~/.bashrc`, it replaces the link with a copy (`dots doctor` reports it);
move its lines to `local.sh` and run `dots link`.

fzf's Ctrl-R, Ctrl-T and Alt-C come from the pinned fzf: `dots link` saves its
`fzf --bash` and `fzf --zsh` output under `~/.local/state/dotfiles/`, and shells
source that file instead of running fzf.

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

Three layers, shown at the left of the bar (`plugins/tmux-layers/README.md`).
Clients attach in TMUX.

| Layer | Keys go to | Enter | Leave |
| --- | --- | --- | --- |
| **TMUX** | tmux, bare keys | attach, `Esc`, `Ctrl-Space` | `Space Space` or `Space i` to SHELL, `v` to SCROLL |
| **SHELL** | the pane | `Space Space` | `Ctrl-Space`, or `Esc` outside nvim, vim |
| **SCROLL** | copy mode | `v`, mouse wheel, drag | `Esc`, `q`, `y` |

Keys in the TMUX layer:

| Key | Does |
| --- | --- |
| `1..8`, `9` | window by number, last window |
| `,` `.` / `Tab` | previous, next / last used window |
| `t` / `r` / `W` | new / rename / kill window |
| `<` `>` | move window |
| `n` | new pane on the roomier axis |
| `\` / `-` | split side by side / stacked |
| `w` / `z` | kill pane / zoom |
| `f` | floating shell (a popup on the `scratch` session), `Ctrl-Space f` inside closes it |
| `h/j/k/l` | move between panes **and nvim windows** (`Ctrl-h/j/k/l` from SHELL too) |
| `H/J/K/L` | resize |
| `s` / `S` | session tree (`plugins/tmux-sessionizer/README.md`) / previous session |
| `p` | pick a project or session (`sesh`, finds directories through zoxide) |
| `Space r` / `Space d` | reload tmux.conf / detach |

In SCROLL: `v` select, `V` line, `Ctrl-v` block, `y` copy to the clipboard.
`Ctrl`+click opens a URL in any layer.

Nothing restores by itself: `Space Ctrl-s` saves everything and `Space Ctrl-r`
restores that save (`tmux-resurrect`). Machine-specific settings:
`~/.config/tmux/local.conf`. Colors and the bar come from
`~/.config/tmux/theme.conf`, in the `theme` package. The bar's icons need a terminal
font with Nerd Font symbols. `tmux.conf` tells tmux what foot, kitty, Ghostty,
WezTerm, Alacritty and xterm-likes (GNOME Terminal, Konsole, Windows Terminal, iTerm2)
can do.

No plugin manager, and no plugin loaders at start (they cost ~520 ms of a ~540 ms
start; now it's ~165 ms). What they did is a few lines in `tmux.conf`: copying goes
through `~/.local/bin/clip` (wl-copy, xclip, pbcopy or clip.exe) and OSC 52,
`Ctrl-h/j/k/l` checks the pane's command (nvim, fzf) without starting a process,
and the floating shell is a `display-popup`. The one plugin cloned is
`tmux-resurrect`, for its save/restore scripts, at the commit in
`tmux/plugins.lock`, next to the two local ones (`tmux-layers`,
`tmux-sessionizer`). `install.sh` removes clones the lock no longer lists.

## nvim

Neovim 0.11, pinned: the treesitter config targets `master`, and `main` needs 0.12.
Leader is **Space**: press it and wait, and which-key lists what follows. Plugins are
pinned in `lazy-lock.json` (commit it). `:Lazy update` moves them forward.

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
python; go once `go` is on PATH), formatters and parsers, with each mason package's
exact version. Add an entry and run `dots install`; mason installs into nvim's data
directory.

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

## ssh

Nothing about your hosts or keys is in this repo. `~/.ssh/config` only includes
`~/.ssh/config.local` and sends used keys to the agent. Write whatever you need in
`config.local`, on the fly. It's per machine, read first so it wins, and `.gitignore`d
as well in case it's ever copied here. If a machine already has a `~/.ssh/config`, the
installer moves it there. Keys are never created or copied: bring them yourself.

Every interactive bash or zsh makes sure an agent is running, at one fixed socket that
all shells share. An agent that's already provided, such as a forwarded one, GNOME's or
macOS's, is used instead. Keys join it when first used, and leave when it stops.
A socket that's there is trusted without asking the agent, which would cost a process
in every shell. If ssh ever says the agent's connection is refused (it was killed),
`rm "$SSH_AUTH_SOCK"` and open a new shell.

## Adding things

A config: `mkdir -p newtool/.config/newtool` (files mirror their path under `~`), then
add `newtool` to `PACKAGES` in `install.sh` and run `dots link`.

A tool: add it to `langs/.config/mise/conf.d/tools.toml` at an exact version, and its
commands to `PINNED_COMMANDS` in `install.sh`. If mise doesn't carry it, add a row to
`.bootstrap/packages.tsv`, and check the names with
`MODE=names .bootstrap/test/distros.sh`.

## Not done yet

- **Backups:** nothing leaves the laptop. Planned for mid-November 2026: a Hetzner
  server as the restic target, once there's budget.
