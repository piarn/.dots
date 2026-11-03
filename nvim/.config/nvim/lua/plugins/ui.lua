return {
  {
    -- loads first so nothing draws in the default colors; catppuccin caches
    -- its compiled highlights, so this costs little at startup
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    config = function()
      require("catppuccin").setup({ flavour = "mocha" })
      vim.cmd.colorscheme("catppuccin")
    end,
  },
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
