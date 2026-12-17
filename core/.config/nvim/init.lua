-- Neovim 0.11, kept small: nvim's own LSP client, completion, netrw and :find,
-- plus a few plugins (LSP configs, mason, treesitter, formatting). Colours:
-- colors/mono.lua from rice (the default scheme without it).
-- Leader is Space. Layout:
--   lua/config/   options, statusline, tabline and winbar (bars), keymaps, autocmds, LSP setup, plugin manager
--   lua/plugins/  one file per plugin (or small group), loaded by lazy.nvim
pcall(vim.cmd.colorscheme, "mono")
require("config.options")
require("config.statusline")
require("config.bars")
require("config.keymaps")
require("config.autocmds")
require("config.lazy")
