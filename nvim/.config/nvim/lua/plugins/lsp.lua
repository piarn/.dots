-- Servers: config/tools.lua. Settings and keys: config/lsp.lua.
-- Status: :checkhealth vim.lsp. Installs: :Mason.
return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    config = function() require("config.lsp").setup() end,
  },
  { "mason-org/mason.nvim", cmd = { "Mason", "MasonInstall", "MasonUninstall", "MasonUpdate" }, opts = {} },
  -- only for the lspconfig -> mason name map in config/bootstrap.lua
  { "mason-org/mason-lspconfig.nvim", lazy = true },
}
