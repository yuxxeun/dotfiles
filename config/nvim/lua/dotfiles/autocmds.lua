local group = vim.api.nvim_create_augroup("dotfiles", { clear = true })
local au = function(event, opts) vim.api.nvim_create_autocmd(event, vim.tbl_extend("force", { group = group }, opts)) end

-- flash what was yanked
au("TextYankPost", { callback = function() vim.hl.on_yank({ timeout = 150 }) end })

-- open a file where it was left
au("BufReadPost", {
  callback = function(ev)
    if vim.tbl_contains({ "gitcommit", "gitrebase" }, vim.bo[ev.buf].filetype) then return end
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- keep splits even when the terminal window is resized
au("VimResized", { callback = function() vim.cmd("tabdo wincmd =") end })

-- q closes help, quickfix and other read-only lists
au("FileType", {
  pattern = { "help", "qf", "man", "lspinfo", "checkhealth", "notify", "query", "git" },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, silent = true, desc = "Close" })
  end,
})

-- text files: wrap lines and check spelling
au("FileType", {
  pattern = { "markdown", "text", "gitcommit" },
  callback = function()
    vim.opt_local.wrap = true
    vim.opt_local.spell = true
  end,
})

-- syntax-tree colours for every file type that has a parser (Neovim brings Lua, Vim, C,
-- Markdown, help and query; nvim-treesitter adds more). Others keep the classic syntax colours.
au("FileType", {
  callback = function(ev) pcall(vim.treesitter.start, ev.buf) end,
})

-- a terminal opens without line numbers, ready to type
au("TermOpen", {
  callback = function()
    vim.opt_local.number = false
    vim.opt_local.relativenumber = false
    vim.opt_local.signcolumn = "no"
    vim.cmd.startinsert()
  end,
})

-- save creates missing folders (:w new/folder/file.lua)
au("BufWritePre", {
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then return end   -- not for urls (oil://, ...)
    local dir = vim.fn.fnamemodify(vim.uv.fs_realpath(ev.match) or ev.match, ":p:h")
    vim.fn.mkdir(dir, "p")
  end,
})

-- reload a file changed outside Neovim (git checkout, a formatter) when coming back to it
au({ "FocusGained", "TermClose", "TermLeave" }, {
  callback = function()
    if vim.o.buftype ~= "nofile" then vim.cmd("checktime") end
  end,
})

-- `dot theme <name>` in a shell changes config/theme.local: follow it, also while Neovim is open
local palette = require("dotfiles.palette")
local function follow_theme()
  if vim.g.colors_name == "dotfiles" and vim.g.dotfiles_theme ~= palette.current_key() then
    vim.cmd.colorscheme("dotfiles")
    vim.cmd.redrawstatus()
  end
end
au("FocusGained", { callback = follow_theme })
local watcher = vim.uv.new_fs_event()
if watcher then
  watcher:start(palette.dir .. "/config", {}, vim.schedule_wrap(function(_, name)
    if name == "theme.local" or name == "themes.json" then
      vim.defer_fn(follow_theme, 100)   -- the file may still be being written
    end
  end))
end

-- :DotTheme [name] — pick a theme for everything (shells, terminals, VS Code, Neovim), the same
-- as `dot theme <name>`. Without a name: a list to choose from.
local function run_theme(key)
  -- the same two steps as `dot theme <name>`: remember it, then re-theme every app
  local dir = palette.dir:gsub("/", "\\")
  local cmd = { vim.fn.executable("pwsh") == 1 and "pwsh" or "powershell", "-NoLogo", "-NoProfile",
                "-ExecutionPolicy", "Bypass", "-Command",
                ("& '%s\\scripts\\theme.ps1' '%s'; if ($?) { & '%s\\install.ps1' -SkipPackages -SkipFont }"):format(dir, key, dir) }
  vim.notify("dot theme " .. key .. " ...", vim.log.levels.INFO)
  vim.system(cmd, { text = true }, vim.schedule_wrap(function(r)
    if r.code ~= 0 then
      vim.notify("dot theme " .. key .. " failed:\n" .. (r.stderr ~= "" and r.stderr or r.stdout), vim.log.levels.ERROR)
    else
      follow_theme()
      vim.notify("theme: " .. key, vim.log.levels.INFO)
    end
  end))
end

vim.api.nvim_create_user_command("DotTheme", function(o)
  if o.args ~= "" then return run_theme(o.args) end
  local now = palette.current_key()
  local items = palette.list()
  vim.ui.select(items, {
    prompt = "dot theme",
    format_item = function(t)
      return (t.key == now and "● " or "  ") .. t.label .. (t.dark and "" or "  (light)")
    end,
  }, function(choice) if choice then run_theme(choice.key) end end)
end, {
  nargs = "?",
  desc = "Pick a dot theme",
  complete = function() return vim.tbl_map(function(t) return t.key end, palette.list()) end,
})
