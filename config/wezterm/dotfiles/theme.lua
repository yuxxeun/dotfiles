-- Colours of `dot theme`: config/themes.json, the theme named in config/theme.local.
-- Both files are watched, so `dot theme <name>` re-colours open windows at once.
local wezterm = require("wezterm")
local repo = require("dotfiles.repo")
local M = {}

function M.palette()
  local all = {}
  local raw = repo.read("config/themes.json")
  if raw then
    local ok, parsed = pcall(repo.json, raw)
    if ok and type(parsed) == "table" then all = parsed end
  end
  local key = (repo.first_line("config/theme.local") or "mocha"):lower()
  local p = all[key] or all.mocha
  if not p then
    key, p = "mocha", {
      dark = true, rosewater = "#f5e0dc", flamingo = "#f2cdcd", pink = "#f5c2e7", mauve = "#cba6f7",
      red = "#f38ba8", maroon = "#eba0ac", peach = "#fab387", yellow = "#f9e2af", green = "#a6e3a1",
      teal = "#94e2d5", sky = "#89dceb", sapphire = "#74c7ec", blue = "#89b4fa", lavender = "#b4befe",
      text = "#cdd6f4", subtext1 = "#bac2de", subtext0 = "#a6adc8", overlay2 = "#9399b2",
      overlay1 = "#7f849c", overlay0 = "#6c7086", surface2 = "#585b70", surface1 = "#45475a",
      surface0 = "#313244", base = "#1e1e2e", mantle = "#181825", crust = "#11111b",
    }
  end
  local c = { key = key }
  for k, v in pairs(p) do c[k] = v end
  c.dark = p.dark ~= false
  return c
end

-- the 16 terminal colours, as Windows Terminal and the others get them (scripts/theme.ps1)
function M.ansi(c)
  local black, white, bblack, bwhite
  if c.dark then black, white, bblack, bwhite = c.surface1, c.subtext1, c.surface2, c.subtext0
  else black, white, bblack, bwhite = c.subtext1, c.surface2, c.subtext0, c.surface1 end
  return { black, c.red, c.green, c.yellow, c.blue, c.mauve, c.teal, white },
         { bblack, c.red, c.green, c.yellow, c.blue, c.mauve, c.teal, bwhite }
end

function M.apply(config)
  local c = M.palette()
  M.current = c
  local ansi, brights = M.ansi(c)
  config.colors = {
    foreground = c.text,
    background = c.base,
    cursor_bg = c.rosewater,
    cursor_fg = c.base,
    cursor_border = c.rosewater,
    selection_fg = c.text,
    selection_bg = c.surface2,
    scrollbar_thumb = c.surface2,
    split = c.overlay0,
    compose_cursor = c.flamingo,
    visual_bell = c.surface0,
    ansi = ansi,
    brights = brights,
    quick_select_label_bg = { Color = c.peach },
    quick_select_label_fg = { Color = c.base },
    quick_select_match_bg = { Color = c.surface2 },
    quick_select_match_fg = { Color = c.text },
    copy_mode_active_highlight_bg = { Color = c.mauve },
    copy_mode_active_highlight_fg = { Color = c.base },
    copy_mode_inactive_highlight_bg = { Color = c.surface2 },
    copy_mode_inactive_highlight_fg = { Color = c.text },
    tab_bar = {
      background = c.crust,
      inactive_tab_edge = c.surface0,
      active_tab = { bg_color = c.mauve, fg_color = c.crust },
      inactive_tab = { bg_color = c.mantle, fg_color = c.overlay1 },
      inactive_tab_hover = { bg_color = c.surface0, fg_color = c.text },
      new_tab = { bg_color = c.crust, fg_color = c.overlay1 },
      new_tab_hover = { bg_color = c.surface0, fg_color = c.text },
    },
  }
  config.window_frame = {
    font = wezterm.font({ family = "JetBrainsMono Nerd Font", weight = "Bold" }),
    active_titlebar_bg = c.crust,
    inactive_titlebar_bg = c.crust,
    button_fg = c.overlay1,
    button_bg = c.crust,
    button_hover_fg = c.text,
    button_hover_bg = c.surface0,
  }
  config.inactive_pane_hsb = { saturation = 0.9, brightness = c.dark and 0.75 or 0.95 }
  config.command_palette_bg_color = c.mantle
  config.command_palette_fg_color = c.text
  config.char_select_bg_color = c.mantle
  config.char_select_fg_color = c.text

  -- `dot theme` writes these: reload when they change
  wezterm.add_to_config_reload_watch_list(repo.path("config/theme.local"))
  wezterm.add_to_config_reload_watch_list(repo.path("config/themes.json"))
end

-- themes for the picker (Ctrl+Shift+K, keys.lua): { key, label, dark } in file order
function M.list()
  local raw = repo.read("config/themes.json") or ""
  local ok, all = pcall(repo.json, raw)
  if not ok or type(all) ~= "table" then return {} end
  local out = {}
  for key in raw:gmatch('\n  "([%w%-]+)"%s*:%s*{') do
    local t = all[key]
    if t then
      table.insert(out, { key = key, label = t.scheme and t.label or ("Catppuccin " .. (t.label or key)), dark = t.dark ~= false })
    end
  end
  return out
end

return M
