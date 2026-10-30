-- Pickers (files, grep, buffers, LSP, git, help...) with fzf-lua, under
-- <leader>f / <leader>s / <leader>g. Inside a picker: Ctrl-q sends the
-- results to quickfix, Ctrl-v/Ctrl-x/Ctrl-t open in a split/tab.
local function fzf(cmd, opts)
  return function() require("fzf-lua")[cmd](opts or {}) end
end

return {
  "ibhagwan/fzf-lua",
  cmd = "FzfLua",
  opts = {
    "default-title",
    fzf_colors = true,
    winopts = { height = 0.85, width = 0.85, preview = { layout = "vertical", vertical = "up:55%" } },
    keymap = { fzf = { ["ctrl-q"] = "select-all+accept" } },
  },
  keys = {
    { "<leader><space>", fzf("files"), desc = "Find files" },
    { "<leader>/", fzf("live_grep"), desc = "Grep project" },
    { "<leader>,", fzf("buffers"), desc = "Buffers" },
    { "<leader>ff", fzf("files"), desc = "Files" },
    { "<leader>fr", fzf("oldfiles"), desc = "Recent files" },
    { "<leader>fc", fzf("files", { cwd = vim.fn.stdpath("config") }), desc = "nvim config files" },
    { "<leader>fd", fzf("files", { cwd = "~/.dotfiles" }), desc = "Dotfiles" },
    { "<leader>sg", fzf("live_grep"), desc = "Grep" },
    { "<leader>sw", fzf("grep_cword"), desc = "Grep word under cursor" },
    { "<leader>sw", fzf("grep_visual"), mode = "x", desc = "Grep selection" },
    { "<leader>sb", fzf("blines"), desc = "Lines in buffer" },
    { "<leader>sh", fzf("helptags"), desc = "Help" },
    { "<leader>sk", fzf("keymaps"), desc = "Keymaps" },
    { "<leader>sm", fzf("manpages"), desc = "Man pages" },
    { "<leader>sd", fzf("diagnostics_document"), desc = "Diagnostics (buffer)" },
    { "<leader>sD", fzf("diagnostics_workspace"), desc = "Diagnostics (workspace)" },
    { "<leader>ss", fzf("lsp_document_symbols"), desc = "Symbols (buffer)" },
    { "<leader>sS", fzf("lsp_live_workspace_symbols"), desc = "Symbols (workspace)" },
    { "<leader>sr", fzf("resume"), desc = "Resume last picker" },
    { "<leader>s:", fzf("command_history"), desc = "Command history" },
    { "<leader>gc", fzf("git_commits"), desc = "Git log" },
    { "<leader>gC", fzf("git_bcommits"), desc = "Git log (buffer)" },
    { "<leader>gs", fzf("git_status"), desc = "Git status" },
    { "<leader>gB", fzf("git_branches"), desc = "Git branches" },
    { "<leader>sR", fzf("lsp_references", { ignore_current_line = true }), desc = "References" },
  },
}
