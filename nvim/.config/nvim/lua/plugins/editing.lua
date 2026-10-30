-- Text editing additions:
--   mini.ai        more text objects: af/if function, ac/ic class (both from
--                  treesitter), aa/ia argument, aq/iq any quote, ab/ib any
--                  bracket, a?/i? prompt; prefix n/l for next/last: cin" cil)
--   mini.surround  gsa{motion}{char} add, gsd{char} delete, gsr{old}{new}
--                  replace (gs, since s is flash)
--   mini.pairs     closes brackets and quotes
--   flash          s{chars} jumps anywhere on screen, S selects a treesitter node
-- Commenting is built in: gcc a line, gc{motion}.
return {
  {
    "nvim-mini/mini.ai",
    event = "VeryLazy",
    opts = function()
      local ai = require("mini.ai")
      return {
        n_lines = 300,
        custom_textobjects = {
          f = ai.gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }),
          c = ai.gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }),
        },
      }
    end,
  },
  {
    "nvim-mini/mini.surround",
    keys = { { "gs", mode = { "n", "x" } } },
    opts = {
      mappings = {
        add = "gsa", delete = "gsd", find = "gsf", find_left = "gsF",
        highlight = "gsh", replace = "gsr", update_n_lines = "gsn",
      },
    },
  },
  { "nvim-mini/mini.pairs", event = "InsertEnter", opts = { modes = { command = false } } },
  {
    "folke/flash.nvim",
    opts = { modes = { search = { enabled = false } } },
    keys = {
      { "s", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash jump" },
      { "S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash treesitter" },
      { "r", mode = "o", function() require("flash").remote() end, desc = "Remote flash" },
    },
  },
}
