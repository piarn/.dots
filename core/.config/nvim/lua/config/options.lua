vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

local o = vim.opt

o.number = true
o.relativenumber = true
o.signcolumn = "yes"           -- no jumping text when signs appear
o.cursorline = true
o.scrolloff = 8
o.sidescrolloff = 8
o.wrap = false
o.colorcolumn = "+1"           -- after 'textwidth', where a filetype sets one
o.termguicolors = true
o.cmdheight = 0               -- commands in a centred box instead (plugins/noice.lua)
o.laststatus = 3               -- one statusline for all windows (config/statusline.lua
                               -- moves it to the top line: 0)
o.splitright = true
o.splitbelow = true
o.list = true
o.listchars = { tab = "» ", trail = "·", nbsp = "␣" }
o.fillchars = { eob = " " }
o.confirm = true               -- ask instead of failing on :q with changes

o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.shiftround = true
o.smartindent = true

o.ignorecase = true
o.smartcase = true
o.inccommand = "split"         -- live preview of :s
o.grepprg = "rg --vimgrep"
o.grepformat = "%f:%l:%c:%m"

o.undofile = true              -- undo survives closing the file
-- No fsync after each write: on btrfs it made every save ~30 ms slower
-- (file + undo file). The kernel still flushes within ~30 s; only a power
-- cut or kernel crash right after a save could lose that save.
o.fsync = false
o.swapfile = false
o.updatetime = 250
o.timeoutlen = 400
o.clipboard = "unnamedplus"    -- y/p use the system clipboard (wl-clipboard)
o.mouse = "a"
o.completeopt = { "menu", "menuone", "noselect", "popup" }
o.diffopt:append({ "algorithm:histogram", "linematch:60" })
-- treesitter folds; foldmethod=expr is set per buffer (config/autocmds.lua),
-- since setting it here would load treesitter before any file is open
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldlevel = 99               -- start unfolded
o.foldtext = ""
o.winborder = "single"        -- floating windows (hover, signature, ...)

-- netrw (- and <leader>e): no banner, tree view
vim.g.netrw_banner = 0
vim.g.netrw_liststyle = 3

-- :find (<leader><space>) lists the project's files with fd, fuzzy-matched;
-- the list is read once per :find, then filtered as you type
if vim.fn.executable("fd") == 1 then
  local files = {}
  function _G.dots_find(arg, complete)
    if #files == 0 or not complete then
      files = vim.fn.systemlist({ "fd", "--type", "f", "--hidden", "--exclude", ".git" })
    end
    return arg == "" and files or vim.fn.matchfuzzy(files, arg)
  end
  o.findfunc = "v:lua.dots_find"
end

-- mason's installed servers and formatters, without loading mason itself
vim.env.PATH = vim.fn.stdpath("data") .. "/mason/bin:" .. vim.env.PATH
