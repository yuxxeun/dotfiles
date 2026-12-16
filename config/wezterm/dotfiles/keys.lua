-- Keys. Windows Terminal's where WezTerm has the same thing, so both feel the same:
--   Ctrl+Shift+T   new tab              Ctrl+Shift+W   close pane/tab
--   Ctrl+Tab       next tab             Ctrl+1..9      tab 1..9  (Alt+1..9 too)
--   Alt+Shift+=    split right          Alt+Shift+-    split below
--   Alt+arrows     move between panes   Alt+Shift+arrows  resize the pane
--   Ctrl+Shift+Z   zoom the pane        Ctrl+Shift+P   command palette
--   Ctrl+Shift+O   launcher (PowerShell, Git Bash, cmd, ...)
--   Ctrl+Shift+F   search               Ctrl+Shift+X   copy mode (select with the keyboard)
--   Ctrl+Shift+Space  quick select (urls, hashes, paths: type the letters to copy)
--   Ctrl+C         copy when something is selected, else interrupt;  Ctrl+V  paste
--   Ctrl+Shift+K   pick a `dot theme` (re-themes every app, like `dot theme <name>`)
--   F11            full screen          Ctrl+= / Ctrl+- / Ctrl+0  font size
local wezterm = require("wezterm")
local act = wezterm.action
local repo = require("dotfiles.repo")
local M = {}

-- Ctrl+C copies a selection (and clears it); with nothing selected it reaches the program
local copy_or_interrupt = wezterm.action_callback(function(window, pane)
  local sel = window:get_selection_text_for_pane(pane)
  if sel and sel ~= "" then
    window:perform_action(act.CopyTo("Clipboard"), pane)
    window:perform_action(act.ClearSelection, pane)
  else
    window:perform_action(act.SendKey({ key = "c", mods = "CTRL" }), pane)
  end
end)

-- the same two steps as `dot theme <name>`: remember it, then re-theme every app (in the background)
local function run_theme(key)
  local dir = repo.dir:gsub("/", "\\")
  local shell = require("dotfiles.shells")
  wezterm.background_child_process({
    shell.pwsh or shell.powershell, "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command",
    string.format("& '%s\\scripts\\theme.ps1' '%s'; if ($?) { & '%s\\install.ps1' -SkipPackages -SkipFont }", dir, key, dir),
  })
end

local pick_theme = wezterm.action_callback(function(window, pane)
  local theme = require("dotfiles.theme")
  local now = theme.current and theme.current.key
  local choices = {}
  for _, t in ipairs(theme.list()) do
    table.insert(choices, { id = t.key, label = (t.key == now and "● " or "  ") .. t.label .. (t.dark and "" or "  (light)") })
  end
  window:perform_action(act.InputSelector({
    title = "dot theme",
    description = "Theme for every app (Enter: pick, Esc: cancel, / : search)",
    fuzzy_description = "Theme: ",
    choices = choices,
    action = wezterm.action_callback(function(_, _, id)
      if id then run_theme(id) end
    end),
  }), pane)
end)

function M.apply(config)
  config.disable_default_key_bindings = false
  local keys = {
    { key = "t", mods = "CTRL|SHIFT", action = act.SpawnTab("CurrentPaneDomain") },
    { key = "w", mods = "CTRL|SHIFT", action = act.CloseCurrentPane({ confirm = true }) },
    { key = "Tab", mods = "CTRL", action = act.ActivateTabRelative(1) },
    { key = "Tab", mods = "CTRL|SHIFT", action = act.ActivateTabRelative(-1) },
    { key = "+", mods = "ALT|SHIFT", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
    { key = "=", mods = "ALT|SHIFT", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
    { key = "_", mods = "ALT|SHIFT", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
    { key = "-", mods = "ALT|SHIFT", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
    { key = "LeftArrow", mods = "ALT", action = act.ActivatePaneDirection("Left") },
    { key = "RightArrow", mods = "ALT", action = act.ActivatePaneDirection("Right") },
    { key = "UpArrow", mods = "ALT", action = act.ActivatePaneDirection("Up") },
    { key = "DownArrow", mods = "ALT", action = act.ActivatePaneDirection("Down") },
    { key = "LeftArrow", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Left", 3 }) },
    { key = "RightArrow", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Right", 3 }) },
    { key = "UpArrow", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Up", 2 }) },
    { key = "DownArrow", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Down", 2 }) },
    { key = "z", mods = "CTRL|SHIFT", action = act.TogglePaneZoomState },
    { key = "p", mods = "CTRL|SHIFT", action = act.ActivateCommandPalette },
    { key = "o", mods = "CTRL|SHIFT", action = act.ShowLauncherArgs({ flags = "FUZZY|LAUNCH_MENU_ITEMS|TABS|DOMAINS", title = "Open" }) },
    { key = "f", mods = "CTRL|SHIFT", action = act.Search({ CaseInSensitiveString = "" }) },
    { key = "x", mods = "CTRL|SHIFT", action = act.ActivateCopyMode },
    { key = " ", mods = "CTRL|SHIFT", action = act.QuickSelect },
    { key = "c", mods = "CTRL", action = copy_or_interrupt },
    { key = "v", mods = "CTRL", action = act.PasteFrom("Clipboard") },
    { key = "c", mods = "CTRL|SHIFT", action = act.CopyTo("Clipboard") },
    { key = "v", mods = "CTRL|SHIFT", action = act.PasteFrom("Clipboard") },
    { key = "k", mods = "CTRL|SHIFT", action = pick_theme },
    { key = "F11", action = act.ToggleFullScreen },
    { key = "=", mods = "CTRL", action = act.IncreaseFontSize },
    { key = "-", mods = "CTRL", action = act.DecreaseFontSize },
    { key = "0", mods = "CTRL", action = act.ResetFontSize },
    { key = "PageUp", mods = "SHIFT", action = act.ScrollByPage(-0.5) },
    { key = "PageDown", mods = "SHIFT", action = act.ScrollByPage(0.5) },
    -- Shift+Enter as its own key (newline in Claude Code and other TUIs, not "submit")
    { key = "Enter", mods = "SHIFT", action = act.SendString("\x1b\r") },
  }
  for i = 1, 9 do
    table.insert(keys, { key = tostring(i), mods = "CTRL", action = act.ActivateTab(i - 1) })
    table.insert(keys, { key = tostring(i), mods = "ALT", action = act.ActivateTab(i - 1) })
  end
  config.keys = keys

  config.mouse_bindings = {
    -- right click: copy the selection, or paste when nothing is selected (as in Windows Terminal)
    {
      event = { Down = { streak = 1, button = "Right" } },
      mods = "NONE",
      action = wezterm.action_callback(function(window, pane)
        local sel = window:get_selection_text_for_pane(pane)
        if sel and sel ~= "" then
          window:perform_action(act.CopyTo("Clipboard"), pane)
          window:perform_action(act.ClearSelection, pane)
        else
          window:perform_action(act.PasteFrom("Clipboard"), pane)
        end
      end),
    },
    -- Ctrl+click opens links; a plain click only selects
    { event = { Up = { streak = 1, button = "Left" } }, mods = "NONE", action = act.CompleteSelection("ClipboardAndPrimarySelection") },
    { event = { Up = { streak = 1, button = "Left" } }, mods = "CTRL", action = act.OpenLinkAtMouseCursor },
    { event = { Down = { streak = 1, button = "Left" } }, mods = "CTRL", action = act.Nop },
  }

  -- the picker in the command palette too (Ctrl+Shift+P, type "theme")
  wezterm.on("augment-command-palette", function()
    return { { brief = "dot theme: pick a theme for every app", icon = "md_palette", action = pick_theme } }
  end)
end

return M
