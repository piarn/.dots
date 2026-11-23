# tmux-sessionizer

Popup tree of sessions → windows → panes, with fzf filtering and a live
preview. Sessions can be **frozen** (snapshot + kill, kept as `❄` rows) and
thawed later; snapshots are cut from tmux-resurrect's save, so it needs
`tmux-plugins/tmux-resurrect` installed alongside.

Keys inside the popup: `enter` jump (thaws frozen), `^f` freeze session,
`^r` rename the selected session / window / pane (frozen sessions and windows too),
`^x` kill node / discard frozen (asks `y` first), `^n` new session named by the query.

Colors come from `@color-*` tmux options (`fg neon acid dim gray surface`),
with built-in fallbacks.

## Use

There's no loader to run: define the popup as a command alias and bind it.

```tmux
set -s command-alias[200] "sessionizer=display-popup -E -w 80% -h 70% -b rounded -T ' sessions ' $HOME/.config/tmux/plugins/tmux-sessionizer/scripts/sessionizer.sh"
bind -T tmux-layer s sessionizer
```

Requires fzf ≥ 0.5x (`--footer`, `--input-border`).
