-- Finding things, moving files, small editing helpers.
return {
  -- icons for files and folders (needs the Nerd Font the installer puts in place)
  { "nvim-tree/nvim-web-devicons", lazy = true },

  -- Space and wait: what the next key does
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "modern",
      delay = 300,
      spec = {
        { "<leader>b", group = "buffer" },
        { "<leader>c", group = "code" },
        { "<leader>f", group = "find" },
        { "<leader>g", group = "git" },
        { "<leader>t", group = "terminal" },
        { "<leader>u", group = "toggle" },
      },
    },
    keys = {
      { "<leader>?", function() require("which-key").show({ global = false }) end, desc = "Keys of this buffer" },
    },
  },

  -- find files, text, buffers, help, ... (Telescope)
  {
    "nvim-telescope/telescope.nvim",
    cmd = "Telescope",
    dependencies = {
      "nvim-lua/plenary.nvim",
      -- faster sorting when a C compiler and make are there (built once)
      { "nvim-telescope/telescope-fzf-native.nvim", build = "make",
        cond = function() return vim.fn.executable("make") == 1 and vim.fn.executable("gcc") == 1 end },
    },
    keys = {
      { "<leader><space>", "<cmd>Telescope find_files<cr>", desc = "Find file" },
      { "<leader>ff", "<cmd>Telescope find_files<cr>", desc = "Files" },
      { "<leader>fg", "<cmd>Telescope live_grep<cr>", desc = "Text in files (grep)" },
      { "<leader>fw", "<cmd>Telescope grep_string<cr>", desc = "Word under cursor" },
      { "<leader>fb", "<cmd>Telescope buffers<cr>", desc = "Open buffers" },
      { "<leader>fr", "<cmd>Telescope oldfiles<cr>", desc = "Recent files" },
      { "<leader>fh", "<cmd>Telescope help_tags<cr>", desc = "Help" },
      { "<leader>fk", "<cmd>Telescope keymaps<cr>", desc = "Keys" },
      { "<leader>fd", "<cmd>Telescope diagnostics<cr>", desc = "Diagnostics" },
      { "<leader>fs", "<cmd>Telescope lsp_document_symbols<cr>", desc = "Symbols in file" },
      { "<leader>f/", "<cmd>Telescope current_buffer_fuzzy_find<cr>", desc = "In this file" },
      { "<leader>fR", "<cmd>Telescope resume<cr>", desc = "Last search again" },
      { "<leader>gc", "<cmd>Telescope git_commits<cr>", desc = "Commits" },
      { "<leader>gs", "<cmd>Telescope git_status<cr>", desc = "Changed files" },
    },
    config = function()
      local actions = require("telescope.actions")
      require("telescope").setup({
        defaults = {
          prompt_prefix = " " .. vim.fn.nr2char(0xf002) .. "  ",   -- magnifier
          selection_caret = vim.fn.nr2char(0xf460) .. " ",
          sorting_strategy = "ascending",
          layout_config = { prompt_position = "top", width = 0.9, height = 0.85, preview_width = 0.55 },
          path_display = { "filename_first" },
          file_ignore_patterns = { "%.git[/\\]", "node_modules[/\\]", "%.local$" },
          mappings = {
            i = { ["<Esc>"] = actions.close, ["<C-j>"] = actions.move_selection_next, ["<C-k>"] = actions.move_selection_previous },
          },
        },
        pickers = {
          find_files = { hidden = true },
          buffers = { sort_mru = true, ignore_current_buffer = true },
        },
      })
      pcall(require("telescope").load_extension, "fzf")
    end,
  },

  -- the folder as a buffer: rename, move, delete files by editing lines, then :w
  {
    "stevearc/oil.nvim",
    lazy = false,
    keys = {
      { "-", "<cmd>Oil<cr>", desc = "Folder of this file" },
      { "<leader>e", "<cmd>Oil --float<cr>", desc = "Files (floating)" },
    },
    opts = {
      default_file_explorer = true,
      delete_to_trash = true,
      skip_confirm_for_simple_edits = true,
      view_options = { show_hidden = true },
      float = { padding = 4, max_width = 100, border = "rounded" },
      keymaps = { ["q"] = "actions.close", ["<BS>"] = "actions.parent" },
    },
  },

  -- pairs, surround, better text objects
  {
    "nvim-mini/mini.nvim",
    version = false,
    event = "VeryLazy",
    config = function()
      require("mini.pairs").setup()
      -- sa) add, sd" delete, sr"' replace surrounding characters
      require("mini.surround").setup()
      -- va( vi" and more: around/inside arguments (a), function calls (f), ...
      require("mini.ai").setup({ n_lines = 500 })
      -- a thin line for the scope the cursor is in
      require("mini.indentscope").setup({ symbol = "│", draw = { delay = 50 } })
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "help", "lazy", "mason", "oil", "TelescopePrompt" },
        callback = function(ev) vim.b[ev.buf].miniindentscope_disable = true end,
      })
    end,
  },
}
