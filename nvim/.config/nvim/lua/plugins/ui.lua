return {
  {
    -- press <leader> (or g, z, ", ...) and wait: every key that follows,
    -- with its description
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "helix",
      spec = {
        { "<leader>b", group = "buffer" },
        { "<leader>c", group = "code" },
        { "<leader>f", group = "find" },
        { "<leader>g", group = "git" },
        { "<leader>h", group = "hunk" },
        { "<leader>s", group = "search" },
        { "<leader>t", group = "terminal" },
        { "<leader>u", group = "toggle" },
        { "<leader>x", group = "diagnostics" },
        { "gs", group = "surround" },
      },
    },
    keys = {
      { "<leader>?", function() require("which-key").show({ global = false }) end, desc = "Buffer keymaps" },
    },
  },
  {
    -- statusline: mode, git, diagnostics, file, LSP progress, position
    "nvim-mini/mini.statusline",
    event = "VeryLazy",
    opts = { use_icons = false },
  },
}
