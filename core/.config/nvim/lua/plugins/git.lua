-- Git changes in the sign column, hunks staged, reset or previewed in place,
-- blame per line. ]h [h move between hunks.
return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPre", "BufNewFile" },
  opts = {
    on_attach = function(buf)
      local gs = require("gitsigns")
      local function map(lhs, rhs, desc) vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc }) end
      map("]h", function() gs.nav_hunk("next") end, "Next hunk")
      map("[h", function() gs.nav_hunk("prev") end, "Previous hunk")
      map("<leader>hs", gs.stage_hunk, "Stage hunk")
      map("<leader>hr", gs.reset_hunk, "Reset hunk")
      map("<leader>hp", gs.preview_hunk, "Preview hunk")
      map("<leader>hb", function() gs.blame_line({ full = true }) end, "Blame line")
      map("<leader>hd", gs.diffthis, "Diff against the index")
    end,
  },
}
