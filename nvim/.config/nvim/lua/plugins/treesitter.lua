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
    main = "nvim-treesitter.configs",
    opts = {
      ensure_installed = require("config.tools").parsers,
      auto_install = true,
      highlight = { enable = true },
      indent = { enable = true },
      -- No incremental_selection: its Ctrl-Space never reaches nvim inside tmux
      -- (tmux-layers takes it); flash's S selects a syntax node instead.
      -- Selecting functions/classes as text objects is mini.ai's (af, ac;
      -- plugins/editing.lua); these are the jumps. No ]c/[c: those stay diff
      -- mode's next/previous change.
      textobjects = {
        move = {
          enable = true,
          set_jumps = true,
          goto_next_start = { ["]f"] = "@function.outer", ["]a"] = "@parameter.inner" },
          goto_previous_start = { ["[f"] = "@function.outer", ["[a"] = "@parameter.inner" },
        },
      },
    },
    dependencies = {
      { "nvim-treesitter/nvim-treesitter-textobjects", branch = "master" },
    },
  },
}
