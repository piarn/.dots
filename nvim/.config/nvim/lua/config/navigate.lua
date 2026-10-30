-- Alt-hjkl moves between nvim windows and, at the edge, on into the
-- neighbouring tmux pane. tmux.conf sends Alt-hjkl to nvim when nvim has
-- the pane, so one set of keys covers both.
local M = {}

local tmux_dir = { h = "L", j = "D", k = "U", l = "R" }

function M.go(dir)
  local before = vim.api.nvim_get_current_win()
  vim.cmd.wincmd(dir)
  if vim.api.nvim_get_current_win() == before and vim.env.TMUX then
    vim.system({ "tmux", "select-pane", "-" .. tmux_dir[dir] })
  end
end

return M
