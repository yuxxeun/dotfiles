-- Code: language servers (Mason installs them), completion, formatting, syntax trees.
--
-- Language servers: :Mason lists them; installed ones start by themselves. Lua's comes along,
-- plus the ones for the stacks picked with `dot stack` (node -> TypeScript, python -> Pyright, ...).

-- `dot stack` picks (packages/stacks.local) -> servers worth installing
local by_stack = {
  node = { "ts_ls", "eslint", "jsonls", "html", "cssls", "tailwindcss" },
  bun = { "ts_ls", "jsonls" },
  deno = { "denols" },
  python = { "pyright", "ruff" },
  go = { "gopls" },
  rust = { "rust_analyzer" },
  cpp = { "clangd" },
  java = { "jdtls" },
  dotnet = { "omnisharp" },
  php = { "intelephense" },
  ruby = { "ruby_lsp" },
}

-- servers Mason can only install with another tool on PATH
local needs = {
  bashls = "npm", jsonls = "npm", yamlls = "npm", ts_ls = "npm", eslint = "npm", html = "npm",
  cssls = "npm", tailwindcss = "npm", pyright = "npm", intelephense = "npm",
  ruff = "python", gopls = "go", ruby_lsp = "gem", jdtls = "java",
}

local function picked_servers()
  local servers, seen = { "lua_ls", "powershell_es", "bashls", "jsonls", "yamlls", "taplo" }, {}
  local dir = require("dotfiles.palette").dir
  local f = io.open(dir .. "/packages/stacks.local", "r")
  if f then
    for line in f:lines() do
      for _, s in ipairs(by_stack[vim.trim(line):match("^[%w%-]+") or ""] or {}) do table.insert(servers, s) end
    end
    f:close()
  end
  return vim.tbl_filter(function(s)
    if seen[s] or (needs[s] and vim.fn.executable(needs[s]) == 0) then return false end
    seen[s] = true
    return true
  end, servers)
end

return {
  -- Lua: knows Neovim's own API (and WezTerm's) while editing these configs
  {
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
        { path = "wezterm-types", mods = { "wezterm" } },
      },
    },
  },
  { "justinsgithub/wezterm-types", lazy = true },

  -- installs language servers, formatters and linters (:Mason)
  {
    "mason-org/mason.nvim",
    cmd = "Mason",
    build = ":MasonUpdate",
    opts = { ui = { border = "rounded", icons = { package_installed = "●", package_pending = "◐", package_uninstalled = "○" } } },
  },
  {
    "mason-org/mason-lspconfig.nvim",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "mason-org/mason.nvim", "neovim/nvim-lspconfig" },
    opts = function()
      return { ensure_installed = picked_servers(), automatic_enable = true }
    end,
    config = function(_, opts)
      -- settings per server (the rest use nvim-lspconfig's defaults)
      vim.lsp.config("lua_ls", {
        settings = { Lua = { workspace = { checkThirdParty = false }, completion = { callSnippet = "Replace" },
                             hint = { enable = true }, diagnostics = { globals = { "vim", "clink", "rl_state" } } } },
      })
      vim.lsp.config("powershell_es", {
        settings = { powershell = { codeFormatting = { preset = "OTBS" } } },
      })
      vim.lsp.config("*", { capabilities = require("blink.cmp").get_lsp_capabilities() })
      require("mason").setup()
      require("mason-lspconfig").setup(opts)
    end,
  },

  -- completion menu: LSP, words in open buffers, paths, snippets
  {
    "saghen/blink.cmp",
    version = "1.*",                  -- prebuilt fuzzy matcher, nothing to compile
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = { "rafamadriz/friendly-snippets" },
    opts = {
      keymap = { preset = "default", ["<Tab>"] = { "select_and_accept", "snippet_forward", "fallback" },
                 ["<S-Tab>"] = { "snippet_backward", "fallback" } },
      appearance = { nerd_font_variant = "mono" },
      completion = {
        menu = { border = "rounded", draw = { columns = { { "kind_icon" }, { "label", "label_description", gap = 1 }, { "source_name" } } } },
        documentation = { auto_show = true, auto_show_delay_ms = 300, window = { border = "rounded" } },
        ghost_text = { enabled = true },
      },
      signature = { enabled = true, window = { border = "rounded" } },
      sources = {
        default = { "lazydev", "lsp", "path", "snippets", "buffer" },
        providers = { lazydev = { name = "LazyDev", module = "lazydev.integrations.blink", score_offset = 100 } },
      },
      cmdline = { completion = { menu = { auto_show = true } } },
      fuzzy = { implementation = "prefer_rust_with_warning" },
    },
  },

  -- formatting: <leader>cf, with the formatter of each language when it is installed,
  -- else the language server's
  {
    "stevearc/conform.nvim",
    cmd = "ConformInfo",
    keys = {
      { "<leader>cf", function() require("conform").format({ async = true, lsp_format = "fallback" }) end,
        mode = { "n", "x" }, desc = "Format" },
    },
    opts = {
      formatters_by_ft = {
        lua = { "stylua" },
        python = { "ruff_format" },
        javascript = { "prettierd", "prettier", stop_after_first = true },
        typescript = { "prettierd", "prettier", stop_after_first = true },
        javascriptreact = { "prettierd", "prettier", stop_after_first = true },
        typescriptreact = { "prettierd", "prettier", stop_after_first = true },
        json = { "prettierd", "prettier", stop_after_first = true },
        css = { "prettierd", "prettier", stop_after_first = true },
        html = { "prettierd", "prettier", stop_after_first = true },
        markdown = { "prettierd", "prettier", stop_after_first = true },
        yaml = { "prettierd", "prettier", stop_after_first = true },
        go = { "gofmt" },
        rust = { "rustfmt" },
        sh = { "shfmt" },
        just = { "just" },
      },
      default_format_opts = { lsp_format = "fallback" },
    },
  },

  -- syntax trees: exact colours, folds and indent for many languages. Neovim brings parsers
  -- for Lua, Vim, C, Markdown and its help; more are built with the tree-sitter CLI and a C
  -- compiler (`dot stack cpp`), when they are there.
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    cond = function()
      return vim.fn.executable("tree-sitter") == 1
        and (vim.fn.executable("gcc") == 1 or vim.fn.executable("cl") == 1 or vim.fn.executable("zig") == 1)
    end,
    config = function()
      require("nvim-treesitter").install({
        "bash", "css", "diff", "html", "javascript", "json", "lua", "markdown", "markdown_inline",
        "powershell", "python", "query", "regex", "toml", "tsx", "typescript", "vim", "vimdoc", "yaml",
      })
      -- indent by syntax tree where a parser is installed
      vim.api.nvim_create_autocmd("FileType", {
        callback = function(ev)
          local lang = vim.treesitter.language.get_lang(vim.bo[ev.buf].filetype)
          if lang and pcall(vim.treesitter.language.inspect, lang) then
            vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },
}
