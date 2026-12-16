local o = vim.opt
local icons = require("dotfiles.icons")

-- look
o.termguicolors = true
o.number = true
o.relativenumber = true
o.signcolumn = "yes"           -- no jumping text when a git or error sign shows up
o.cursorline = true
o.cursorlineopt = "number,line"
o.laststatus = 3               -- one statusline for the whole window
o.showmode = false             -- the statusline shows the mode
o.ruler = false
o.wrap = false
o.linebreak = true             -- when wrap is on (:set wrap), break between words
o.breakindent = true
o.scrolloff = 8
o.sidescrolloff = 8
o.list = true
o.listchars = { tab = "» ", trail = "·", nbsp = "␣", extends = "›", precedes = "‹" }
o.fillchars = { eob = " ", fold = " ", foldopen = icons.fold_open, foldsep = " ", foldclose = icons.fold_closed }
o.pumheight = 12
o.winborder = "rounded"        -- floating windows (hover, signature, diagnostics)
o.splitright = true
o.splitbelow = true
o.splitkeep = "screen"
o.shortmess:append({ I = true, c = true, W = true })   -- no intro screen, fewer messages

-- no bell, no flashing (the same as the shells and vim)
o.belloff = "all"
o.visualbell = false
o.errorbells = false

-- editing
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.softtabstop = 2
o.shiftround = true
o.smartindent = true
o.ignorecase = true
o.smartcase = true
o.inccommand = "split"         -- :%s/a/b shows every change live
o.virtualedit = "block"
o.mouse = "a"
o.clipboard = "unnamedplus"    -- y and p use the Windows clipboard
o.undofile = true
o.undolevels = 5000
o.swapfile = false
o.confirm = true               -- ask instead of failing on :q with unsaved changes
o.updatetime = 250
o.timeoutlen = 400
o.completeopt = { "menuone", "noselect", "popup", "fuzzy" }
o.wildmode = { "longest:full", "full" }
o.jumpoptions = "stack,view"

-- folds by syntax tree when a parser is there, all open at the start
o.foldlevel = 99
o.foldlevelstart = 99
o.foldmethod = "expr"
o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
o.foldtext = ""

-- Windows: :!cmd and :terminal run PowerShell (7 when installed), with UTF-8 output
if vim.fn.has("win32") == 1 then
  local shell = vim.fn.executable("pwsh") == 1 and "pwsh" or "powershell"
  o.shell = shell
  o.shellcmdflag = "-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command "
    .. "[Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.UTF8Encoding]::new();"
    .. "$PSDefaultParameterValues['Out-File:Encoding']='utf8';"
  o.shellredir = '2>&1 | %%{ "$_" } | Out-File %s; exit $LastExitCode'
  o.shellpipe = '2>&1 | %%{ "$_" } | Tee-Object %s; exit $LastExitCode'
  o.shellquote = ""
  o.shellxquote = ""
end

-- the matching file type for files the dotfiles use
vim.filetype.add({
  extension = { doskey = "dosini" },
  filename = { ["justfile"] = "just", [".minttyrc"] = "dosini", minttyrc = "dosini", vimrc = "vim" },
  pattern = { [".*/config/themes%.json"] = "json", [".*%.local"] = "conf" },
})

-- diagnostics: signs with icons, the message at the end of the line, worst first
vim.diagnostic.config({
  severity_sort = true,
  underline = true,
  update_in_insert = false,
  virtual_text = { spacing = 2, prefix = "●", source = "if_many" },
  float = { border = "rounded", source = "if_many" },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = icons.error,
      [vim.diagnostic.severity.WARN] = icons.warn,
      [vim.diagnostic.severity.INFO] = icons.info,
      [vim.diagnostic.severity.HINT] = icons.hint,
    },
  },
})
