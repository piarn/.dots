-- The top line and the line above each window, no plugin.
-- Tabline: the status (mode, git ... diagnostics, servers, position: config/
-- statusline.lua) around the open files, the current one in the desktop's
-- accent, [+] unsaved; click one to switch. Winbar: folder › file › the function (struct, impl...)
-- the cursor is in, from treesitter.
local M = {}

local function lit(s) return (s:gsub("%%", "%%%%")) end

function M.tabline()
  local stl = require("config.statusline")
  local out, cur = {}, vim.api.nvim_get_current_buf()
  for _, b in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    local name = b.name == "" and "[No Name]" or vim.fn.fnamemodify(b.name, ":t")
    local hl = b.bufnr == cur and "%#TabLineSel#" or "%#TabLine#"
    out[#out + 1] = ("%s%%%d@v:lua.require'config.bars'.click@ %s%s %%X"):format(
      hl, b.bufnr, lit(name), b.changed == 1 and " [+]" or "")
  end
  return stl.left() .. "%#TabLineFill# " .. table.concat(out, "%#TabLineFill# ") .. "%#TabLineFill#%=" .. stl.right()
end

function M.click(bufnr) vim.api.nvim_set_current_buf(bufnr) end

-- scopes worth naming: node types containing one of these words
local kinds = { "function", "method", "struct", "class", "impl", "enum", "union", "module", "namespace", "trait" }
local function scope(type)
  if type:find("call") or type:find("pointer") or type:find("type_identifier") then return false end
  for _, k in ipairs(kinds) do
    if type:find(k) then return true end
  end
end

-- a definition's name: its "name" field, or (C) the identifier at the end of
-- its declarator chain: function_definition > function_declarator > identifier
local function name_of(node, buf)
  local n = node:field("name")[1]
  if not n then
    n = node:field("declarator")[1]
    while n and n:field("declarator")[1] do n = n:field("declarator")[1] end
  end
  if n and n:named_child_count() == 0 then return vim.treesitter.get_node_text(n, buf) end
end

local function context(buf)
  local ok, node = pcall(vim.treesitter.get_node, { bufnr = buf, ignore_injections = false })
  local names = {}
  while ok and node do
    if scope(node:type()) then
      local name = name_of(node, buf)
      if name then table.insert(names, 1, name) end
    end
    node = node:parent()
  end
  return names
end

function M.winbar()
  local buf = vim.api.nvim_get_current_buf()
  local path = vim.fn.expand("%:~:.")
  local parts = vim.split(path, "/", { plain = true })
  local file = table.remove(parts)
  local out = {}
  for _, dir in ipairs(parts) do out[#out + 1] = "%#WinBarDir#" .. lit(dir) end
  out[#out + 1] = "%#WinBarFile#" .. lit(file)
  for _, name in ipairs(context(buf)) do out[#out + 1] = "%#WinBarScope#" .. lit(name) end
  return " " .. table.concat(out, "%#WinBarSep# › ") .. "%#WinBar#"
end

vim.o.showtabline = 2
vim.o.tabline = "%!v:lua.require'config.bars'.tabline()"

local group = vim.api.nvim_create_augroup("dots-bars", { clear = true })
-- the winbar only on windows showing a file (not help, quickfix, the debugger's)
vim.api.nvim_create_autocmd("BufWinEnter", {
  group = group,
  callback = function(ev)
    local file = vim.bo[ev.buf].buftype == "" and vim.api.nvim_buf_get_name(ev.buf) ~= ""
    vim.wo.winbar = file and "%{%v:lua.require'config.bars'.winbar()%}" or ""
  end,
})
vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
  group = group,
  callback = function()
    vim.cmd.redrawstatus()
    vim.cmd.redrawtabline()
  end,
})
-- indent guides: a dotted line at each indent level of space-indented code,
-- spaced by the buffer's shiftwidth (tabs keep their » mark)
local function guides()
  local sw = vim.fn.shiftwidth()
  vim.opt_local.listchars:append({ leadmultispace = "┊" .. (" "):rep(math.max(sw - 1, 0)) })
end
vim.api.nvim_create_autocmd("BufWinEnter", { group = group, callback = guides })
vim.api.nvim_create_autocmd("OptionSet", { group = group, pattern = { "shiftwidth", "tabstop" }, callback = guides })

return M
