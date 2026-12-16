-- dotfiles · WezTerm. install.ps1 writes ~/.wezterm.lua, which loads this.
--
-- The same as the other terminals here: colours of `dot theme`, JetBrainsMono Nerd Font at the
-- `dot font-size`, a 125 x 20 window (`dot window-size`), no bell, PowerShell first.
--   dotfiles/theme.lua   colours, from config/themes.json (follows `dot theme` while open)
--   dotfiles/size.lua    font size and window size, from config/*.local and the screen
--   dotfiles/shells.lua  PowerShell, Git Bash, cmd (Clink), and the launcher menu
--   dotfiles/keys.lua    keys: Windows Terminal's where they exist
--   dotfiles/tabs.lua    tab titles with the program's icon, clock on the right
local wezterm = require("wezterm")
local config = wezterm.config_builder()

local theme = require("dotfiles.theme")
local size = require("dotfiles.size")
local shells = require("dotfiles.shells")

-- colours
theme.apply(config)

-- font: the Nerd Font the installer puts in place, the size the other terminals use
config.font = wezterm.font_with_fallback({
  { family = "JetBrainsMono Nerd Font", weight = "Regular" },
  "JetBrainsMono NF",
  "Segoe UI Emoji",
})
config.font_size = size.font_pt()
config.line_height = 1.2              -- the same spacing as Hyper and Windows Terminal (fastfetch logo: photo2logo.py)
config.harfbuzz_features = { "calt=1", "liga=1" }
config.freetype_load_target = "Light"
config.cell_width = 1.0

-- window: 125 x 20 characters, centred once when WezTerm starts; a window resized by hand stays
local cols, rows = size.window()
config.initial_cols = cols
config.initial_rows = rows
config.window_padding = { left = 20, right = 20, top = 16, bottom = 16 }
config.window_decorations = "INTEGRATED_BUTTONS|RESIZE"
config.integrated_title_button_style = "Windows"
config.window_close_confirmation = "AlwaysPrompt"
config.adjust_window_size_when_changing_font_size = false
config.window_background_opacity = 1.0
config.win32_system_backdrop = "Disable"
size.center_on_start()

-- no bell, no flashing
config.audible_bell = "Disabled"
config.visual_bell = { fade_in_duration_ms = 0, fade_out_duration_ms = 0, target = "BackgroundColor" }

-- cursor: a bar, like the other terminals; steady while typing, blinking when idle
config.default_cursor_style = "BlinkingBar"
config.cursor_blink_rate = 600
config.cursor_blink_ease_in = "Constant"
config.cursor_blink_ease_out = "Constant"
config.cursor_thickness = "2px"

-- scrolling, rendering
config.scrollback_lines = 20000
config.enable_scroll_bar = false
config.max_fps = 120
config.animation_fps = 60
config.check_for_updates = false        -- winget updates it (`dot upgrade`)
config.automatically_reload_config = true
config.status_update_interval = 1000

-- shells and the launcher (Ctrl+Shift+O)
shells.apply(config)

-- keys and mouse
require("dotfiles.keys").apply(config)

-- tab bar
require("dotfiles.tabs").apply(config)

-- ~/.wezterm.local.lua: your own settings on this machine, applied last (not in git)
local home = wezterm.home_dir:gsub("\\", "/")
local f = io.open(home .. "/.wezterm.local.lua", "r")
if f then
  f:close()
  local ok, extra = pcall(dofile, home .. "/.wezterm.local.lua")
  if ok and type(extra) == "function" then extra(config)
  elseif not ok then wezterm.log_error("~/.wezterm.local.lua: " .. tostring(extra)) end
end

return config
