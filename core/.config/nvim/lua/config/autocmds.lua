local group = vim.api.nvim_create_augroup("dots", { clear = true })
local au = function(event, opts)
  opts.group = group
  vim.api.nvim_create_autocmd(event, opts)
end

au("TextYankPost", {
  desc = "Flash what was yanked",
  callback = function() vim.hl.on_yank({ timeout = 150 }) end,
})

au("BufReadPost", {
  desc = "Reopen a file where it was left",
  callback = function(ev)
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

au("QuickFixCmdPost", {
  desc = "Open the quickfix list after :grep",
  pattern = "grep",
  command = "cwindow",
})

au("FileType", {
  desc = "Treesitter folds (foldexpr in config/options.lua)",
  callback = function() vim.opt_local.foldmethod = "expr" end,
})

au({ "FocusGained", "TermClose", "TermLeave" }, {
  desc = "Reload files changed outside nvim",
  command = "checktime",
})

au("VimResized", {
  desc = "Equalise splits when the terminal resizes",
  command = "wincmd =",
})

au("FileType", {
  desc = "Two-space indent where that's the convention",
  pattern = { "lua", "json", "jsonc", "yaml", "toml", "html", "css", "javascript", "typescript", "tsx", "nix" },
  callback = function()
    vim.bo.shiftwidth = 2
    vim.bo.tabstop = 2
  end,
})

au("FileType", {
  desc = "Real tabs where the language wants them",
  pattern = { "go", "make", "gitconfig" },
  callback = function() vim.bo.expandtab = false end,
})

au("FileType", {
  desc = "Wrap and spell-check prose",
  pattern = { "markdown", "gitcommit", "text" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.spell = true
  end,
})

au("FileType", {
  desc = "q closes help-like windows",
  pattern = { "help", "qf", "man", "checkhealth", "lspinfo" },
  callback = function(ev)
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, silent = true })
  end,
})

au("TermOpen", {
  desc = "Terminals: no numbers, start typing",
  callback = function()
    vim.opt_local.number = false
    vim.opt_local.relativenumber = false
    vim.opt_local.signcolumn = "no"
    vim.cmd.startinsert()
  end,
})

-- Gentoo: ebuilds and portage files
vim.filetype.add({
  pattern = {
    [".*/etc/portage/package%..*"] = "conf",
    [".*/etc/portage/sets/.*"] = "conf",
  },
})
