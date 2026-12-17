-- Formatting via conform: the tools below, or the LSP when there's none.
-- On save when enabled (<leader>uf toggles, per session); <leader>cf any time.
vim.g.format_on_save = true

return {
  "stevearc/conform.nvim",
  -- loaded right after startup, in idle time: loading it on the first save
  -- made that save ~40 ms slower
  event = "VeryLazy",
  cmd = "ConformInfo",
  keys = {
    { "<leader>cf", function() require("conform").format({ async = true }) end, mode = { "n", "x" }, desc = "Format" },
    {
      "<leader>uf",
      function()
        vim.g.format_on_save = not vim.g.format_on_save
        vim.notify("format on save: " .. (vim.g.format_on_save and "on" or "off"))
      end,
      desc = "Toggle format on save",
    },
  },
  opts = {
    formatters_by_ft = {
      lua = { "stylua" },
      sh = { "shfmt" },
      bash = { "shfmt" },
      go = { "goimports" },   -- formats like gofmt as well
      json = { "jq" },
      python = { "ruff_organize_imports", "ruff_format" },
    },
    default_format_opts = { lsp_format = "fallback" },
    format_on_save = function()
      if vim.g.format_on_save then
        return { timeout_ms = 1000 }
      end
    end,
    formatters = {
      shfmt = { prepend_args = { "-i", "4", "-ci" } },
    },
  },
}
