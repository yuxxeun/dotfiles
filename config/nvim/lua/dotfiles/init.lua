-- Load order: settings and keys first, so they hold even if a plugin fails to load.
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

require("dotfiles.options")
require("dotfiles.keymaps")
require("dotfiles.autocmds")
require("dotfiles.terminal").setup()
require("dotfiles.statusline").setup()
require("dotfiles.start").setup()   -- `nvim` alone: the devil and a short menu

-- colours before plugins, so the first screen is already themed
pcall(vim.cmd.colorscheme, "dotfiles")

-- DOTFILES_NO_PLUGINS=1: only the config itself (CI checks it this way, and it is a quick way to
-- tell whether a problem comes from a plugin)
if (vim.env.DOTFILES_NO_PLUGINS or "") == "" then require("dotfiles.lazy") end
