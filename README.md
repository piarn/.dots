# dots

Shell and terminal tools, set up the same way on any Linux distro (macOS mostly
works too) and in any terminal. The look lives in a separate repo, `rice`. The
dots work without it, in plain colours.

| Part | What | Installed |
| --- | --- | --- |
| `core/` | bash and fish (the same two-line prompt), tmux (with tmux-layers; sesh for sessions), nvim, lf, lazygit, btop, git (delta, difftastic), ripgrep, dive, podman, mise (`~/.mise`), clang-format, `~/.config/env` | always |
| `desktop/` | sway with its own bar (`sway-status`), spiral tiling (`spiral`), wmenu menus (`menu`), `osd`, `mic-led`, `rec`, `shot`, `xdg-open`, gtklock, mpv | `--desktop` |

```sh
./install.sh            # core
./install.sh --desktop  # core and desktop
```

`install.sh` links every file into `$HOME`. Anything already at a target moves to
`~/.local/state/dots/backup/<time>/` first. Re-run it after adding a file. Edits
to linked files take effect directly. Then run `first-online` once: it installs
the mise languages and tools and nvim's plugins, parsers and language servers.

Install the programs from your distro's packages; nothing here installs packages.
Core uses fzf, fd, eza, bat, zoxide, delta, difftastic, tealdeer and ouch where
present; the prompt counts a compose project's containers with podman.

Stands alone: nullpad (Void on a ThinkPad) pulls this repo and `rice` in, not
the other way round. What only fits that machine stays in nullpad (`hw-check`,
the package list, the charge limit and power-mode setup `menu power` writes to;
without it those entries just fail).

## Hooks for other repos

- `~/.config/env` (POSIX sh, read by bash and fish login shells and by a desktop
  session) sources every `~/.config/env.d/*.sh`.
- fish reads `~/.config/fish/conf.d/*.fish`.
- tmux sources `~/.config/tmux/theme.conf`, then `local.conf`, if present.
- nvim uses the `mono` colorscheme if present.
- git includes `~/.config/git/local` (name, e-mail, signing) and `~/.config/git/rice`.
- lf sources `~/.config/lf/rice.lfrc` if present.
- sway includes `~/.config/sway/config.d/*` at the end; its bar has `id main`.
- mpv includes `~/.config/mpv/rice.conf` (mpv warns once if it's absent).

## Desktop defaults

The desktop opens `$TERMINAL` (default foot) and `$BROWSER` (LibreWolf if
installed, else firefox); `desktop/.config/env.d/sway.sh` sets the defaults.
Other programs it calls: wmenu, mako, gtklock, swayidle, wlsunset, cliphist,
wl-clipboard, brightnessctl, PipeWire (wpctl, pactl), jq,
grim, slurp, wf-recorder, imv, udisks2, NetworkManager
(nmcli), bluez (bluetoothctl), loginctl (systemd-logind or elogind); where
present, flatpak (its apps in the launcher), pandoc (`xdg-open` shows a .docx as
HTML) and python3 (`mic-led`). The bar's update count uses `xbps-install` and
shows nothing elsewhere; its VPN block sees WireGuard/tun links,
NetworkManager VPNs and Tailscale (only while it is Running).

Idle never locks or blanks the screen; sleep always locks first (gtklock).
`spiral` splits each new window along the focused one's longer side (dwindle).
`mic-led` keeps a laptop's mic-mute LED in step with PipeWire's mute (the
kernel's `ctl-led` switches; nothing happens without them).

`test-menus.sh` checks the menus and `xdg-open` against recorded tool output, in
a few seconds, with no desktop running.
