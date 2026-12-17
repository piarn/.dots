-- Syntax highlighting, indent and folds from treesitter parsers (built
-- locally with gcc). Parser list: config/tools.lua. `master` is the branch
-- for Neovim 0.11; `main` needs 0.12.
return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "master",
    event = { "BufReadPost", "BufNewFile" },
    cmd = { "TSInstall", "TSUpdate" },
    build = ":TSUpdate",
    -- before the plugin registers its query directives (config/tsfix.lua)
    init = function() require("config.tsfix") end,
    main = "nvim-treesitter.configs",
    opts = {
      ensure_installed = require("config.tools").parsers,
      auto_install = true,
      highlight = { enable = true },
      indent = { enable = true },
    },
  },
  -- the function (struct, loop...) the cursor is in stays pinned at the top
  -- while its body scrolls past; at most 3 lines
  {
    "nvim-treesitter/nvim-treesitter-context",
    event = { "BufReadPost", "BufNewFile" },
    opts = { max_lines = 3, multiline_threshold = 1 },
  },
}
