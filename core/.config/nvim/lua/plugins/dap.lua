-- Debugger: gdb's own DAP mode (gdb -i dap, no adapter to install) for C, C++
-- and Rust. On a host: Launch. On an MCU: start the probe's gdb server (openocd
-- on :3333, probe-rs gdb on :1337), then "Attach to a gdb server". Void's gdb is
-- built with every architecture (ARM, RISC-V, AVR...), so one gdb does both.
-- nvim-dap-view opens with a session (variables, watches, stack, breakpoints,
-- REPL; the winbar letters switch) and closes when it ends.
return {
  "mfussenegger/nvim-dap",
  dependencies = {
    { "igorlfs/nvim-dap-view", opts = { auto_toggle = true } },
  },
  keys = {
    { "<F5>", function() require("dap").continue() end, desc = "Debug: start / continue" },
    { "<F10>", function() require("dap").step_over() end, desc = "Debug: step over" },
    { "<F11>", function() require("dap").step_into() end, desc = "Debug: step into" },
    { "<F12>", function() require("dap").step_out() end, desc = "Debug: step out" },
    { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "Breakpoint" },
    { "<leader>dc", function() require("dap").run_to_cursor() end, desc = "Run to cursor" },
    { "<leader>dr", function() require("dap").repl.toggle() end, desc = "Debug REPL" },
    { "<leader>dh", function() require("dap.ui.widgets").hover() end, desc = "Value under cursor" },
    { "<leader>dq", function() require("dap").terminate() end, desc = "Stop debugging" },
    { "<leader>dv", "<cmd>DapViewToggle<cr>", desc = "Debug view" },
  },
  config = function()
    local dap = require("dap")
    dap.adapters.gdb = { type = "executable", command = "gdb", args = { "--interpreter=dap", "--quiet" } }
    local function ask(prompt, default, completion)
      return function() return vim.fn.input(prompt, default, completion) end
    end
    local configs = {
      {
        name = "Launch",
        type = "gdb",
        request = "launch",
        program = ask("Program: ", vim.fn.getcwd() .. "/", "file"),
        cwd = "${workspaceFolder}",
        stopAtBeginningOfMainSubprogram = false,
      },
      {
        name = "Attach to a gdb server (openocd :3333, probe-rs :1337)",
        type = "gdb",
        request = "attach",
        target = ask("gdb server: ", "localhost:3333"),
        program = ask("ELF with symbols: ", vim.fn.getcwd() .. "/", "file"),
        cwd = "${workspaceFolder}",
      },
    }
    for _, ft in ipairs({ "c", "cpp", "rust" }) do
      dap.configurations[ft] = configs
    end
    vim.fn.sign_define("DapBreakpoint", { text = "B", texthl = "DapBreakpoint" })
    vim.fn.sign_define("DapStopped", { text = ">", texthl = "DapStopped", linehl = "Visual" })
  end,
}
