-- Neovim 0.11. Leader is Space; press it and wait for which-key to list
-- what follows. Layout:
--   lua/config/   options, keymaps, autocmds, LSP setup, plugin manager
--   lua/plugins/  one file per plugin (or small group), loaded by lazy.nvim
require("config.options")
require("config.keymaps")
require("config.autocmds")
require("config.lazy")
