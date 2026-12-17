-- nvim-treesitter's master branch (frozen; main needs nvim 0.12) registers its
-- query predicates and directives with `all = false`, which nvim 0.11 dropped:
-- each capture now arrives as a list of nodes, and markdown's code fences (the
-- LSP hover window) failed with "attempt to call method 'range'". Its handlers
-- get the last node of each capture, as `all = false` used to give them.
-- shortcut: remove once on nvim 0.12 and nvim-treesitter's main branch.
local q = vim.treesitter.query
for _, fn in ipairs({ "add_predicate", "add_directive" }) do
  local orig = q[fn]
  q[fn] = function(name, handler, opts)
    if type(opts) == "table" and opts.all == false then
      local h = handler
      handler = function(match, ...)
        local last = {}
        for id, nodes in pairs(match) do
          last[id] = type(nodes) == "table" and nodes[#nodes] or nodes
        end
        return h(last, ...)
      end
    end
    return orig(name, handler, opts)
  end
end
