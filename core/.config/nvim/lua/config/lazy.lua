-- lazy.nvim: installs itself on first start, then every spec in
-- lua/plugins/. Versions are pinned in lazy-lock.json (commit it);
-- :Lazy update moves them forward, :Lazy restore goes back to the lock.
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  local out = vim.fn.system({
    "git", "clone", "--filter=blob:none", "--branch=stable",
    "https://github.com/folke/lazy.nvim.git", lazypath,
  })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({ { "Failed to clone lazy.nvim:\n" .. out, "ErrorMsg" } }, true, {})
    return
  end
  -- the commit lazy-lock.json pins, or a new machine starts on today's stable
  -- and rewrites the lock
  local ok, lock = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(vim.fn.stdpath("config") .. "/lazy-lock.json"), "\n"))
  end)
  local commit = ok and lock["lazy.nvim"] and lock["lazy.nvim"].commit
  if commit then vim.fn.system({ "git", "-C", lazypath, "checkout", "-q", commit }) end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup("plugins", {
  install = { colorscheme = { "mono" } },
  -- plain text, not Nerd Font glyphs: any font in any terminal
  ui = {
    icons = {
      cmd = "cmd ", config = "config ", event = "event ", favorite = "* ", ft = "ft ",
      init = "init ", import = "import ", keys = "keys ", lazy = "lazy ", plugin = "plugin ",
      runtime = "runtime ", require = "require ", source = "source ", start = "start ",
    },
  },
  checker = { enabled = false },
  change_detection = { notify = false },
  rocks = { enabled = false },
  performance = {
    rtp = {
      disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
    },
  },
})
