-- Files as an editable buffer: `-` opens the current file's directory.
-- Rename/delete/create by editing lines and :w; Enter opens, `-` goes up,
-- g. shows dotfiles, g? lists the keys. <leader>e does the same at the
-- project root.
return {
  "stevearc/oil.nvim",
  lazy = false,   -- so `nvim some/dir` opens in oil
  opts = {
    default_file_explorer = true,
    delete_to_trash = true,          -- ~/.local/share/Trash, recoverable
    skip_confirm_for_simple_edits = true,
    view_options = { show_hidden = false },
    keymaps = { ["q"] = "actions.close" },
  },
  keys = {
    { "-", "<cmd>Oil<cr>", desc = "Parent directory" },
    { "<leader>e", function() require("oil").open(vim.fn.getcwd()) end, desc = "Explorer (cwd)" },
  },
}
