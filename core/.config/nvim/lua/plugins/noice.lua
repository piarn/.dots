-- Commands in a box in the middle of the screen; the bottom command line is
-- gone (cmdheight=0, config/options.lua) so code gets the full height. Short
-- messages show for a moment at the bottom right, long ones (:ls, :messages)
-- in a split. LSP hover, signature help and progress stay nvim's own (the top
-- line shows progress). Plain characters for the prompts: no icon font.
return {
  "folke/noice.nvim",
  event = "VeryLazy",
  dependencies = { "MunifTanjim/nui.nvim" },
  opts = {
    cmdline = {
      format = {
        cmdline = { icon = ":" },
        search_down = { icon = "/" },
        search_up = { icon = "?" },
        filter = { icon = "$" },
        lua = { icon = "lua" },
        help = { icon = "help" },
        calculator = { icon = "=" },
        input = { icon = ">" },
      },
    },
    messages = { view = "mini", view_error = "mini", view_warn = "mini" },
    notify = { view = "mini" },
    lsp = {
      progress = { enabled = false },
      hover = { enabled = false },
      signature = { enabled = false },
      message = { view = "mini" },
    },
    presets = { long_message_to_split = true },
    -- message levels as letters, not icon-font glyphs
    format = { level = { icons = { error = "E ", warn = "W ", info = "I " } } },
  },
}
