-- dotfiles · Neovim. install.ps1 points %LOCALAPPDATA%\nvim\init.lua here.
--
-- Works without any plugin (options, keys, colours from `dot theme`, statusline, terminal);
-- plugins come from lazy.nvim the first time Neovim starts with git and a network.
--   lua/dotfiles/options.lua     editor settings
--   lua/dotfiles/keymaps.lua     keys (leader: Space); press Space and wait for the list
--   lua/dotfiles/autocmds.lua    small automatic things (yank flash, last position, theme reload)
--   lua/dotfiles/palette.lua     the colours of `dot theme`, from config/themes.json
--   colors/dotfiles.lua          the colour scheme built from that palette
--   lua/dotfiles/statusline.lua  the bottom line
--   lua/dotfiles/terminal.lua    a floating terminal (Ctrl+\)
--   lua/dotfiles/plugins/*.lua   plugins, one file per area

if vim.fn.has("nvim-0.11") == 0 then
  vim.api.nvim_echo({ { "dotfiles: this config needs Neovim 0.11 or newer (winget upgrade Neovim.Neovim)", "WarningMsg" } }, true, {})
  return
end

-- this folder, wherever the repo lives (also when started with `nvim -u config/nvim/init.lua`)
local here = debug.getinfo(1, "S").source:sub(2):gsub("\\", "/"):match("(.*)/init%.lua$")
vim.g.dotfiles_nvim = here
vim.opt.rtp:prepend(here)

require("dotfiles")
