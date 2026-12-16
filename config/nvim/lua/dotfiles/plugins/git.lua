-- Git: changed lines in the sign column, hunks, blame.
return {
  {
    "lewis6991/gitsigns.nvim",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      signs = {
        add = { text = "▎" }, change = { text = "▎" }, delete = { text = "▁" },
        topdelete = { text = "▔" }, changedelete = { text = "▎" }, untracked = { text = "┆" },
      },
      current_line_blame_opts = { delay = 300 },
      preview_config = { border = "rounded" },
      on_attach = function(buf)
        local gs = require("gitsigns")
        local function map(lhs, rhs, desc, mode)
          vim.keymap.set(mode or "n", lhs, rhs, { buffer = buf, desc = desc, silent = true })
        end
        map("]h", function() gs.nav_hunk("next") end, "Next change")
        map("[h", function() gs.nav_hunk("prev") end, "Previous change")
        map("<leader>gp", gs.preview_hunk, "Preview change")
        map("<leader>gr", gs.reset_hunk, "Undo change", { "n", "x" })
        map("<leader>ga", gs.stage_hunk, "Stage change", { "n", "x" })
        map("<leader>gA", gs.stage_buffer, "Stage file")
        map("<leader>gb", function() gs.blame_line({ full = true }) end, "Who wrote this line")
        map("<leader>gB", gs.toggle_current_line_blame, "Blame at line end on/off")
        map("<leader>gd", gs.diffthis, "Diff of this file")
        map("ih", ":<C-u>Gitsigns select_hunk<cr>", "Change (text object)", { "o", "x" })
      end,
    },
  },
}
