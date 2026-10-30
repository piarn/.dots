-- Completion: LSP, paths, snippets, buffer words. The menu opens as you
-- type; Enter accepts, Ctrl-n/Ctrl-p (or Up/Down) move, Ctrl-e closes,
-- Tab/Shift-Tab jump through snippet fields.
return {
  "saghen/blink.cmp",
  version = "1.*",   -- release builds ship the prebuilt fuzzy matcher
  event = { "InsertEnter", "CmdlineEnter" },
  dependencies = { "rafamadriz/friendly-snippets" },
  opts = {
    keymap = { preset = "enter" },
    completion = {
      documentation = { auto_show = true, auto_show_delay_ms = 300 },
      list = { selection = { preselect = true, auto_insert = false } },
    },
    signature = { enabled = true },
    sources = {
      default = { "lsp", "path", "snippets", "buffer" },
    },
    cmdline = { completion = { menu = { auto_show = true } } },
  },
}
