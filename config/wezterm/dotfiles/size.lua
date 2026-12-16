-- Font size and window size, the same as the other terminals (scripts/font-size.ps1):
--   config/font-size.local    points, or auto (from the screen height, worked out by install.ps1)
--   config/window-size.local  columns x rows (default 125 x 20)
local wezterm = require("wezterm")
local repo = require("dotfiles.repo")
local M = {}

M.default_cols, M.default_rows = 125, 20

-- Points: config/font-size.local when set by hand, else the size install.ps1 worked out for this
-- screen (%LOCALAPPDATA%\dotfiles\font-size.txt). Asking WezTerm for the screen here
-- (wezterm.gui.screens) would hang it while it starts, before the first window.
function M.font_pt()
  local v = tonumber(repo.first_line("config/font-size.local") or "")
  if v then return v end
  local f = io.open((os.getenv("LOCALAPPDATA") or "") .. "\\dotfiles\\font-size.txt", "r")
  if f then
    v = tonumber((f:read("*l") or ""):match("%d+%.?%d*") or "")
    f:close()
  end
  return v or 14
end

function M.window()
  local v = repo.first_line("config/window-size.local") or ""
  local c, r = v:match("^(%d+)%s*[x, ]%s*(%d+)$")
  return tonumber(c) or M.default_cols, tonumber(r) or M.default_rows
end

-- centre the first window on the screen it opens on. Only when WezTerm starts: windows opened
-- later, and windows resized by hand, keep their place and size.
function M.center_on_start()
  wezterm.on("gui-startup", function(cmd)
    local _, _, window = wezterm.mux.spawn_window(cmd or {})
    local gui = window:gui_window()
    if not gui then return end
    local ok, screens = pcall(wezterm.gui.screens)
    if not ok then return end
    local s = screens.active or screens.main
    local d = gui:get_dimensions()
    local x = s.x + math.max(0, math.floor((s.width - d.pixel_width) / 2))
    local y = s.y + math.max(0, math.floor((s.height - d.pixel_height) / 2))
    gui:set_position(x, y)
  end)
end

return M
