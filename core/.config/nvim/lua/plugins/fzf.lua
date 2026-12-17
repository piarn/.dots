-- Pickers through fzf, rg and fd: files, grep, buffers, help, LSP symbols,
-- diagnostics, git. Plain text, no icons; colours from the colorscheme.
return {
  "ibhagwan/fzf-lua",
  cmd = "FzfLua",
  keys = {
    { "<leader><space>", "<cmd>FzfLua files<cr>", desc = "Find file" },
    { "<leader>/", "<cmd>FzfLua live_grep<cr>", desc = "Grep project" },
    { "<leader>,", "<cmd>FzfLua buffers<cr>", desc = "Buffers" },
    { "<leader>fr", "<cmd>FzfLua oldfiles<cr>", desc = "Recent files" },
    { "<leader>fw", "<cmd>FzfLua grep_cword<cr>", desc = "Grep word under cursor" },
    { "<leader>fh", "<cmd>FzfLua helptags<cr>", desc = "Help" },
    { "<leader>fk", "<cmd>FzfLua keymaps<cr>", desc = "Keymaps" },
    { "<leader>fs", "<cmd>FzfLua lsp_document_symbols<cr>", desc = "Symbols (file)" },
    { "<leader>fS", "<cmd>FzfLua lsp_live_workspace_symbols<cr>", desc = "Symbols (project)" },
    { "<leader>fd", "<cmd>FzfLua diagnostics_workspace<cr>", desc = "Diagnostics (project)" },
    { "<leader>gs", "<cmd>FzfLua git_status<cr>", desc = "Git status" },
    { "<leader>f.", "<cmd>FzfLua resume<cr>", desc = "Resume last picker" },
  },
  opts = {
    fzf_colors = true,
    defaults = { file_icons = false, git_icons = false },
  },
}
