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

      vim.g.lean_config = {
        mappings = true,  -- <LocalLeader>i toggles the infoview; see :help lean-mappings
      }
    end,
  },
}
