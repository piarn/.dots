-- The one list of what nvim expects: language servers (lspconfig names),
-- formatters (mason names) and treesitter parsers. Servers start only when
-- a file of their language opens, so the list costs disk, not startup.
-- Add an entry and run `dots install` (or :MasonInstall <name>).
local has_go = vim.fn.executable("go") == 1

local M = {
  servers = { "lua_ls", "bashls", "clangd", "basedpyright", "ruff" },
  formatters = { "stylua", "shfmt" },
  parsers = {
    "bash", "c", "cpp", "diff", "gitcommit", "git_rebase", "lua", "luadoc",
    "make", "markdown", "markdown_inline", "python", "query", "vim", "vimdoc",
    "json", "toml", "yaml",
  },
}

-- go comes from mise (`mise use -g go`); its tools only once it's there
if has_go then
  table.insert(M.servers, "gopls")
  table.insert(M.formatters, "goimports")
  vim.list_extend(M.parsers, { "go", "gomod", "gosum" })
end

return M
