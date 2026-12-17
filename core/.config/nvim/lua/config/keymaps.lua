-- Keys that don't belong to a plugin. Plugin keys sit with their plugin in
-- lua/plugins/; LSP keys are in config/lsp.lua. Neovim 0.11's own defaults
-- stay: gc comment, grn rename, gra code action, grr references, gri
-- implementation, gO symbols, K hover, [d ]d diagnostics, Ctrl-s signature.
local map = vim.keymap.set

map("n", "<Esc>", "<cmd>nohlsearch<cr>")
map("n", "<leader>w", "<cmd>write<cr>", { desc = "Write" })
map("n", "<leader>q", "<cmd>confirm quit<cr>", { desc = "Quit window" })
map("n", "<leader>Q", "<cmd>confirm qall<cr>", { desc = "Quit all" })

-- move by display line when wrapped, keep counts working
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true })

-- keep the cursor centred on big jumps and search hits
map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")
map("n", "n", "nzzzv")
map("n", "N", "Nzzzv")

-- move selected lines, keep selection when indenting
map("x", "J", ":m '>+1<cr>gv=gv", { silent = true })
map("x", "K", ":m '<-2<cr>gv=gv", { silent = true })
map("x", "<", "<gv")
map("x", ">", ">gv")

-- paste over a selection without losing what was yanked
map("x", "<leader>p", '"_dP', { desc = "Paste, keep register" })

-- buffers
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Previous buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "<leader>bd", "<cmd>bdelete<cr>", { desc = "Delete buffer" })
map("n", "<leader>bo", "<cmd>%bdelete|edit#|bdelete#<cr>", { desc = "Delete other buffers" })

-- windows: Ctrl-hjkl, crossing into the tmux pane beyond at the edge (tmux.conf
-- hands these keys to nvim, so nvim hands them back)
local function nav(key, pane)
  return function()
    local win = vim.api.nvim_get_current_win()
    vim.cmd.wincmd(key)
    if vim.env.TMUX and vim.api.nvim_get_current_win() == win then
      vim.system({ "tmux", "select-pane", "-" .. pane })
    end
  end
end
map({ "n", "t" }, "<C-h>", nav("h", "L"), { desc = "Window left" })
map({ "n", "t" }, "<C-j>", nav("j", "D"), { desc = "Window down" })
map({ "n", "t" }, "<C-k>", nav("k", "U"), { desc = "Window up" })
map({ "n", "t" }, "<C-l>", nav("l", "R"), { desc = "Window right" })

-- files, grep, buffers: fzf-lua (lua/plugins/fzf.lua); :find (fd) and :grep (rg)
-- still work. The file browser is netrw.
map("n", "-", "<cmd>Explore<cr>", { desc = "File browser (this file's directory)" })
map("n", "<leader>e", "<cmd>Explore .<cr>", { desc = "File browser (cwd)" })

-- quickfix
map("n", "]q", "<cmd>cnext<cr>", { desc = "Next quickfix" })
map("n", "[q", "<cmd>cprev<cr>", { desc = "Previous quickfix" })

-- diagnostics
-- wrapped, so vim.diagnostic loads on first use, not at startup
map("n", "<leader>xd", function() vim.diagnostic.open_float() end, { desc = "Line diagnostics" })
map("n", "<leader>xq", function() vim.diagnostic.setqflist() end, { desc = "Diagnostics to quickfix" })

-- terminal: Esc Esc back to normal mode
map("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Leave terminal mode" })
map("n", "<leader>tt", "<cmd>botright split | resize 15 | terminal<cr>", { desc = "Terminal below" })

-- toggles
map("n", "<leader>uw", "<cmd>set wrap!<cr>", { desc = "Toggle wrap" })
map("n", "<leader>ur", "<cmd>set relativenumber!<cr>", { desc = "Toggle relative numbers" })
map("n", "<leader>ud", function()
  vim.diagnostic.enable(not vim.diagnostic.is_enabled())
end, { desc = "Toggle diagnostics" })
