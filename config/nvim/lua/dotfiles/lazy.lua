-- Plugins, managed by lazy.nvim (:Lazy). Downloaded once into %LOCALAPPDATA%\nvim-data\lazy;
-- versions are pinned in lazy-lock.json next to this config, so every machine gets the same.
-- Without git or a network the editor still starts, just without them.
local root = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"

if not vim.uv.fs_stat(root) then
  if vim.fn.executable("git") == 0 then
    vim.notify("dotfiles: git not found, plugins skipped", vim.log.levels.WARN)
    return
  end
  vim.api.nvim_echo({ { "Installing plugins (once) ...", "MoreMsg" } }, true, {})
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable",
                              "https://github.com/folke/lazy.nvim.git", root })
  if vim.v.shell_error ~= 0 then
    vim.notify("dotfiles: could not download lazy.nvim (offline?), plugins skipped\n" .. out, vim.log.levels.WARN)
    return
  end
end
vim.opt.rtp:prepend(root)

local here = vim.g.dotfiles_nvim
require("lazy").setup({
  spec = { { import = "dotfiles.plugins" } },
  lockfile = here .. "/lazy-lock.json",
  defaults = { lazy = false },
  install = { colorscheme = { "dotfiles" } },
  checker = { enabled = false },             -- `dot upgrade` updates plugins (:Lazy update)
  change_detection = { notify = false },
  ui = { border = "rounded", backdrop = 100 },
  rocks = { enabled = false },               -- no plugin here needs luarocks
  performance = {
    rtp = {
      -- lazy resets the runtime path for a fast start: keep this config folder in it
      paths = { here },
      disabled_plugins = { "gzip", "netrwPlugin", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
    },
  },
})
