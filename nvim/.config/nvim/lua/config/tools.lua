-- The one list of what nvim expects: language servers (lspconfig names),
-- formatters (mason names) and treesitter parsers. Servers start only when
-- a file of their language opens, so the list costs disk, not startup.
-- Add an entry and run `dots install` (or :MasonInstall <name>).
local has_go = vim.fn.executable("go") == 1

local M = {
  servers = { "lua_ls", "bashls", "clangd", "basedpyright", "ruff" },
  formatters = { "stylua", "shfmt" },
  -- mason names; bashls runs shellcheck by itself when it's on PATH
  linters = { "shellcheck" },
  parsers = {
    "bash", "c", "cpp", "diff", "dockerfile", "gitcommit", "git_rebase", "lua",
    "luadoc", "make", "markdown", "markdown_inline", "proto", "python", "query",
    "vim", "vimdoc", "json", "toml", "yaml",
  },
}

-- Exact versions, by mason name, for what config/bootstrap.lua installs. To move
-- one: change it here and :MasonInstall <name>@<version>.
M.versions = {
  ["lua-language-server"] = "3.19.2",
  ["bash-language-server"] = "5.8.1",
  clangd = "23.1.0",
  basedpyright = "1.40.2",
  ruff = "0.17.3",
  gopls = "v0.23.0",
  stylua = "v2.6.0",
  shfmt = "v3.14.1",
  goimports = "v0.52.0",
  shellcheck = "v0.11.0",
}

-- go comes from mise (`mise use -g go`); its tools only once it's there
if has_go then
  table.insert(M.servers, "gopls")
  table.insert(M.formatters, "goimports")
  vim.list_extend(M.parsers, { "go", "gomod", "gosum" })
end

return M
