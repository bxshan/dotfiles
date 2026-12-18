return {
  {
    -- Lean 4 support: starts the Lean language server and opens the infoview
    -- (the side window showing the goal at the cursor).
    "Julian/lean.nvim",
    event = { "BufReadPre *.lean", "BufNewFile *.lean" },
    init = function()
      -- elan (the Lean toolchain manager) is on PATH only in login shells
      -- (~/.zprofile), so add it here for Neovim started from any other shell.
      local elan_bin = vim.fn.expand("~/.elan/bin")
      if vim.fn.isdirectory(elan_bin) == 1 and not vim.env.PATH:find(elan_bin, 1, true) then
        vim.env.PATH = elan_bin .. ":" .. vim.env.PATH
      end

      -- Second window under the infoview showing the goal over the last few
      -- steps (see lua/box/lean_steps.lua).
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "lean",
        callback = function(event)
          require("box.lean_steps").attach(event.buf)
        end,
      })

      vim.g.lean_config = {
        mappings = true,  -- <LocalLeader>i toggles the infoview; see :help lean-mappings
        ft = {
          -- Files matching these patterns open read-only. The plugin's default
          -- list also has '.*/src/lean/.*' (meant for Lean's own library
          -- source), which matches everything under ~/src/lean. That source
          -- lives inside ~/.elan, so the two patterns below still cover it.
          nomodifiable = {
            ".*/.elan/.*",  -- installed Lean toolchains
            ".*/.lake/.*",  -- a project's downloaded dependencies (Mathlib)
          },
        },
      }
    end,
  },
}
