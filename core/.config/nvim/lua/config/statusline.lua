-- Status, no plugin, shown in the top line with the open files (config/bars.lua). Left: the mode (NORMAL in the desktop's accent), the git
-- branch with gitsigns' +added ~changed -removed, the file. Right: errors and
-- warnings, the language servers attached (with their progress while they
-- index: clangd 42%), the filetype, line:column and %.
local M = {}
local progress = {} -- server name: "42%" while it works

local names = {
  n = "NORMAL", i = "INSERT", v = "VISUAL", V = "V-LINE", ["\22"] = "V-BLOCK",
  s = "SELECT", S = "S-LINE", ["\19"] = "S-BLOCK", R = "REPLACE", c = "COMMAND",
  t = "TERMINAL", r = "PROMPT", ["!"] = "SHELL",
}
local colours = {
  i = "StlModeInsert", t = "StlModeInsert", R = "StlModeReplace", c = "StlModeCommand",
  v = "StlModeVisual", V = "StlModeVisual", ["\22"] = "StlModeVisual",
}

-- a literal % in a branch or file name would start a statusline item
local function lit(s) return (s:gsub("%%", "%%%%")) end

-- mode and git: the left of the top line (config/bars.lua) and of render()
function M.left()
  local mode = vim.api.nvim_get_mode().mode
  local k = mode:sub(1, 1)
  local out = { "%#" .. (colours[k] or "StlMode") .. "# " .. (names[k] or mode) .. " %*" }

  local g = vim.b.gitsigns_status_dict
  if g and g.head and g.head ~= "" then
    local s = " " .. lit(g.head)
    for _, d in ipairs({ { "added", "+" }, { "changed", "~" }, { "removed", "-" } }) do
      if (g[d[1]] or 0) > 0 then s = s .. " " .. d[2] .. g[d[1]] end
    end
    out[#out + 1] = "%#StlDim#" .. s .. "%*"
  end
  return table.concat(out)
end

-- diagnostics, servers, filetype, position: the right
function M.right()
  local out = {}
  local n, sev = vim.diagnostic.count(0), vim.diagnostic.severity
  if (n[sev.ERROR] or 0) > 0 then out[#out + 1] = "%#StlError#E" .. n[sev.ERROR] .. "%* " end
  if (n[sev.WARN] or 0) > 0 then out[#out + 1] = "%#StlWarn#W" .. n[sev.WARN] .. "%* " end
  local servers = {}
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
    servers[#servers + 1] = client.name .. (progress[client.name] and (" " .. progress[client.name]) or "")
  end
  if #servers > 0 then out[#out + 1] = "%#StlDim#" .. lit(table.concat(servers, " ")) .. "%* " end
  if vim.bo.filetype ~= "" then out[#out + 1] = vim.bo.filetype .. " " end
  out[#out + 1] = "%#StlPos# %l:%c %P %*"
  return table.concat(out)
end

-- the classic bottom statusline with the same parts (unused: the top line
-- carries them; set 'statusline' to %!v:lua.require'config.statusline'.render())
function M.render()
  local file = vim.fn.expand("%:~:.")
  return M.left() .. " " .. (file == "" and "[No Name]" or lit(file)) .. "%( %m%r%)%=" .. M.right()
end

-- the status sits in the top line instead (config/bars.lua), so no bottom line,
-- and no mode or ruler in the command line. nvim still needs a line between
-- windows stacked above each other (code over the debugger panel): a thin rule.
vim.o.statusline = "%#WinSeparator#%{repeat('─', winwidth(0))}"
vim.o.laststatus = 0
vim.o.showmode = false
vim.o.ruler = false
local function redraw()
  vim.cmd.redrawstatus()
  vim.cmd.redrawtabline()
end
vim.api.nvim_create_autocmd({ "ModeChanged", "DiagnosticChanged", "LspAttach", "LspDetach" }, {
  callback = redraw,
})
vim.api.nvim_create_autocmd("LspProgress", {
  callback = function(ev)
    local v, client = ev.data.params.value, vim.lsp.get_client_by_id(ev.data.client_id)
    if not client or type(v) ~= "table" then return end
    progress[client.name] = v.kind ~= "end" and (v.percentage and (v.percentage .. "%") or "...") or nil
    redraw()
  end,
})
vim.api.nvim_create_autocmd("User", {
  pattern = "GitSignsUpdate",
  callback = redraw,
})

return M
