-- CI: load the Neovim config without plugins and check it with every theme.
-- Run as: DOTFILES=<repo> DOTFILES_NO_PLUGINS=1 nvim --headless -l .github/nvim-check.lua
local dot = (vim.env.DOTFILES or "."):gsub("\\", "/")
local failed = 0
local function fail(msg) io.stderr:write("FAIL " .. msg .. "\n"); failed = failed + 1 end

local ok, err = pcall(dofile, dot .. "/config/nvim/init.lua")
if not ok then fail("init.lua: " .. tostring(err)); os.exit(1) end

local palette = require("dotfiles.palette")
local themes = palette.list()
if #themes < 2 then fail("only " .. #themes .. " themes listed") end

-- every theme: the colour scheme applies and Normal gets the theme's own background
local saved = io.open(palette.local_file, "r")
local before = saved and saved:read("*a")
if saved then saved:close() end
for _, t in ipairs(themes) do
  local f = assert(io.open(palette.local_file, "w")); f:write(t.key .. "\n"); f:close()
  local applied, e = pcall(vim.cmd.colorscheme, "dotfiles")
  local want = palette.get().base
  local got = vim.api.nvim_get_hl(0, { name = "Normal" }).bg
  if not applied then fail(t.key .. ": " .. tostring(e))
  elseif not got or string.format("#%06x", got) ~= want:lower() then fail(t.key .. ": Normal bg " .. tostring(got and string.format("#%06x", got)) .. ", want " .. want)
  else io.stdout:write(t.key .. " ok\n") end
end
if before then local f = io.open(palette.local_file, "w"); f:write(before); f:close() else os.remove(palette.local_file) end

-- the statusline draws in each mode-independent state without falling back to "%f"
local line = require("dotfiles.statusline").render()
if line == "%f" or not line:find("NORMAL", 1, true) then fail("statusline: " .. line) end

-- the floating terminal module and the theme command exist
if vim.fn.exists(":DotTheme") ~= 2 then fail(":DotTheme missing") end
if vim.fn.exists(":DotTerm") ~= 2 then fail(":DotTerm missing") end

-- the start screen: the devil from fastfetch/ in a tall window, the one-line menu in a short one
for _, size in ipairs({ { 40, 120, "full" }, { 20, 125, "compact" } }) do
  vim.o.lines, vim.o.columns = size[1], size[2]
  vim.cmd("DotStart")
  local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
  local logo = select(2, text:gsub("\226\150[\128\132\136]", ""))
  if vim.bo.filetype ~= "dotfiles-start" then fail("start screen not opened")
  elseif logo < 100 then fail(size[3] .. " start screen: no logo (" .. logo .. " blocks)")
  elseif not text:find("[q]", 1, true) then fail(size[3] .. " start screen: no menu")
  else io.stdout:write("start screen " .. size[3] .. " ok\n") end
end
if vim.v.errmsg ~= "" then fail("errmsg: " .. vim.v.errmsg) end

io.stdout:write(failed == 0 and "all good\n" or (failed .. " failed\n"))
os.exit(failed == 0 and 0 or 1)
