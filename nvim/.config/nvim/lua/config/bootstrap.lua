-- Headless first-run setup, called by install.sh:
--   nvim --headless -c 'lua require("config.bootstrap").run()'
-- Installs every treesitter parser and mason package from config/tools.lua
-- that's missing, waits for them, and quits. Safe to re-run.
local M = {}

local function log(msg)
  io.stdout:write(msg .. "\n")
end

local function mason_packages()
  local tools = require("config.tools")
  local map = require("mason-lspconfig").get_mappings().lspconfig_to_package
  local pkgs = {}
  for _, server in ipairs(tools.servers) do
    table.insert(pkgs, map[server] or server)
  end
  vim.list_extend(pkgs, tools.formatters)
  vim.list_extend(pkgs, tools.linters)
  return pkgs
end

function M.run()
  local tools = require("config.tools")

  log("    treesitter: " .. #tools.parsers .. " parsers")
  require("nvim-treesitter.install").ensure_installed_sync(tools.parsers)

  local registry = require("mason-registry")
  local done = false
  registry.refresh(function() done = true end)
  vim.wait(60000, function() return done end, 200)

  local pending, started = {}, vim.uv.now()
  for _, name in ipairs(mason_packages()) do
    local ok, pkg = pcall(registry.get_package, name)
    if not ok then
      log("    mason: unknown package " .. name)
    elseif not pkg:is_installed() then
      log("    mason: installing " .. name)
      pending[name] = pkg
      pkg:install({ version = tools.versions[name] })
    end
  end
  -- finished = installed, or no longer installing (failed); the grace
  -- period covers installs that haven't started yet
  vim.wait(600000, function()
    for name, pkg in pairs(pending) do
      -- is_installed() can already be true while the install is still running
      if pkg:is_installing() then
        -- keep waiting
      elseif pkg:is_installed() then
        log("    mason: " .. name .. " ok")
        pending[name] = nil
      elseif vim.uv.now() - started > 5000 then
        log("    mason: " .. name .. " FAILED (:Mason for the log)")
        pending[name] = nil
      end
    end
    return next(pending) == nil
  end, 500)
  vim.cmd("qall!")
end

return M
