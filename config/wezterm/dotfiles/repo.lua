-- Where the dotfiles repo is, and small file helpers shared by the other modules.
local wezterm = require("wezterm")
local M = {}

-- The repo: the ~/.wezterm.lua stub puts "<repo>/config/wezterm/?.lua" on package.path (WezTerm's
-- Lua has no debug library to ask a file where it is). Else $DOTFILES, else ~/dotfiles.
local from_path = package.path:match("([^;]*)/config/wezterm/%?%.lua")
local env = os.getenv("DOTFILES")
M.dir = (from_path or (env and env ~= "" and env) or (wezterm.home_dir .. "/dotfiles")):gsub("\\", "/")

function M.path(rel) return M.dir .. "/" .. rel end

function M.read(rel)
  local f = io.open(M.path(rel), "r")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- first line of a file, trimmed, or nil
function M.first_line(rel)
  local s = M.read(rel)
  if not s then return nil end
  local line = s:match("^%s*([^\r\n]-)%s*[\r\n]") or s:match("^%s*(.-)%s*$")
  return line ~= "" and line or nil
end

function M.exists(path)
  local f = io.open(path, "r")
  if f then f:close() return true end
  return false
end

-- JSON, with whichever decoder this WezTerm has
function M.json(text)
  if wezterm.serde and wezterm.serde.json_decode then return wezterm.serde.json_decode(text) end
  return wezterm.json_parse(text)
end

return M
