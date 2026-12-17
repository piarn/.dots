-- LSP with Neovim 0.11's own client: nvim-lspconfig only supplies the
-- server definitions (its lsp/*.lua files), servers come from mason's bin
-- directory (on PATH, config/options.lua), and vim.lsp.enable starts each
-- one when a file of its language opens. No mason code runs at startup.
local M = {}

function M.setup()
  vim.lsp.config("lua_ls", {
    settings = {
      Lua = {
        runtime = { version = "LuaJIT" },
        workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
        hint = { enable = true },
        telemetry = { enable = false },
      },
    },
  })

  vim.lsp.config("gopls", {
    settings = { gopls = { gofumpt = true, staticcheck = true } },
  })

  vim.lsp.config("basedpyright", {
    settings = { basedpyright = { analysis = { typeCheckingMode = "standard" } } },
  })

  -- Cross compilers (Arm GCC from mise) may tell clangd their system headers.
  -- (C style without a project .clang-format: ~/.clang-format.)
  local home = vim.env.HOME
  vim.lsp.config("clangd", {
    cmd = {
      "clangd",
      "--query-driver=" .. home .. "/.mise/installs/**/arm-none-eabi-*," .. home .. "/.mise/shims/arm-none-eabi-*,/usr/bin/*gcc,/usr/bin/*g++",
    },
  })

  vim.lsp.enable(require("config.tools").servers)

  vim.diagnostic.config({
    severity_sort = true,
    virtual_text = { spacing = 2, source = "if_many" },
    float = { source = true },
    signs = {
      text = {
        [vim.diagnostic.severity.ERROR] = "E",
        [vim.diagnostic.severity.WARN] = "W",
        [vim.diagnostic.severity.INFO] = "I",
        [vim.diagnostic.severity.HINT] = "H",
      },
    },
  })

  vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("dots-lsp", { clear = true }),
    callback = function(ev)
      local client = vim.lsp.get_client_by_id(ev.data.client_id)
      local map = function(lhs, rhs, desc)
        vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, desc = desc })
      end
      -- Completion: nvim's own popup, opened as you type a word or a server's
      -- trigger character (. :: ->). Ctrl-n/Ctrl-p pick, Ctrl-y accepts.
      if client and client:supports_method("textDocument/completion") then
        local chars = vim.split("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_", "")
        vim.list_extend(chars, client.server_capabilities.completionProvider.triggerCharacters or {})
        client.server_capabilities.completionProvider.triggerCharacters = chars
        vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
      end
      -- grn, gra, grr, gri, gO, K are 0.11 defaults (config/keymaps.lua)
      map("gd", vim.lsp.buf.definition, "Go to definition")
      map("gD", vim.lsp.buf.declaration, "Go to declaration")
      map("gy", vim.lsp.buf.type_definition, "Go to type definition")
      if client and client:supports_method("textDocument/inlayHint") then
        map("<leader>uh", function()
          vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf }), { bufnr = ev.buf })
        end, "Toggle inlay hints")
      end
      -- ruff's hover is a stub next to basedpyright's
      if client and client.name == "ruff" then
        client.server_capabilities.hoverProvider = false
      end
    end,
  })
end

return M
