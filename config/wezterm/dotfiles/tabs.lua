-- Tab bar: rounded tabs with the running program's icon and the folder, and on the right
-- the clock (like the prompt's) and a note while a key table or the leader is active.
local wezterm = require("wezterm")
local M = {}

-- a Nerd Font glyph by name; "" when this WezTerm's list doesn't know the name
local nf = setmetatable({}, { __index = function(_, name)
  local ok, g = pcall(function() return wezterm.nerdfonts[name] end)
  return ok and g or ""
end })
local left_end, right_end = nf.ple_left_half_circle_thick, nf.ple_right_half_circle_thick

-- program -> icon (a tab shows what runs in it: nvim, node, git, ...)
local icons = {
  pwsh = nf.md_powershell, powershell = nf.md_powershell, bash = nf.cod_terminal_bash,
  cmd = nf.cod_terminal_cmd, nvim = nf.custom_neovim, vim = nf.custom_vim,
  node = nf.md_nodejs, bun = nf.md_food_croissant, deno = nf.md_language_typescript,
  python = nf.md_language_python, py = nf.md_language_python, go = nf.md_language_go,
  cargo = nf.dev_rust, rustc = nf.dev_rust, git = nf.dev_git, lazygit = nf.dev_git,
  ssh = nf.md_ssh, just = nf.md_hammer_wrench, winget = nf.md_package_variant,
  fastfetch = nf.md_information, claude = nf.md_robot_happy, htop = nf.md_chart_areaspline,
  btop = nf.md_chart_areaspline, docker = nf.dev_docker, npm = nf.dev_npm, pnpm = nf.dev_npm,
  yazi = nf.md_folder, lf = nf.md_folder,
}

local function program(pane)
  local name = pane.foreground_process_name or ""
  name = name:match("([^/\\]+)$") or name
  return (name:gsub("%.exe$", ""):lower())
end

local function folder(pane)
  local cwd = pane.current_working_dir
  if not cwd then return nil end
  local path = type(cwd) == "string" and cwd or cwd.file_path or tostring(cwd)   -- a Url object (or a string in old versions)
  path = path:gsub("^file://[^/]*", ""):gsub("/$", "")
  local home = wezterm.home_dir:gsub("\\", "/")
  path = path:gsub("^/(%a:)", "%1")
  if path:lower() == home:lower() then return "~" end
  return path:match("([^/\\]+)$")
end

function M.title(tab)
  local pane = tab.active_pane
  if tab.tab_title and tab.tab_title ~= "" then return tab.tab_title end   -- named by hand (double click)
  local prog = program(pane)
  local icon = icons[prog] ~= "" and icons[prog] or nf.cod_terminal
  local shell = prog == "pwsh" or prog == "powershell" or prog == "bash" or prog == "cmd"
  local where = folder(pane)
  local text = shell and (where or prog) or prog .. (where and ("  " .. where) or "")
  if pane.is_zoomed then text = text .. "  " .. nf.md_magnify_plus_outline end
  return icon .. "  " .. text
end

function M.apply(config)
  config.use_fancy_tab_bar = false
  config.tab_bar_at_bottom = false
  config.hide_tab_bar_if_only_one_tab = false   -- the bar holds the window buttons
  config.show_new_tab_button_in_tab_bar = true
  config.tab_max_width = 32
  config.show_tab_index_in_tab_bar = false

  wezterm.on("format-tab-title", function(tab, _, _, _, hover, max_width)
    local c = require("dotfiles.theme").current or {}
    local bar = c.crust
    local bg, fg = c.mantle, c.overlay1
    if tab.is_active then bg, fg = c.mauve, c.crust
    elseif hover then bg, fg = c.surface0, c.text end
    local title = M.title(tab)
    title = wezterm.truncate_right(title, math.max(4, max_width - 4))
    return {
      { Background = { Color = bar } }, { Foreground = { Color = bg } }, { Text = " " .. left_end },
      { Background = { Color = bg } }, { Foreground = { Color = fg } },
      { Attribute = { Intensity = tab.is_active and "Bold" or "Normal" } }, { Text = title },
      { Background = { Color = bar } }, { Foreground = { Color = bg } }, { Text = right_end },
    }
  end)

  -- right side: key table / leader note, workspace when not the default one, clock
  wezterm.on("update-status", function(window)
    local c = require("dotfiles.theme").current or {}
    local cells = {}
    local mode = window:active_key_table()
    if window:leader_is_active() then mode = "leader" end
    if mode then
      table.insert(cells, { Foreground = { Color = c.peach } })
      table.insert(cells, { Text = nf.md_keyboard .. " " .. mode .. "   " })
    end
    local ws = window:active_workspace()
    if ws and ws ~= "default" then
      table.insert(cells, { Foreground = { Color = c.lavender } })
      table.insert(cells, { Text = nf.cod_window .. " " .. ws .. "   " })
    end
    table.insert(cells, { Foreground = { Color = c.yellow } })
    table.insert(cells, { Text = nf.md_clock_outline .. " " .. wezterm.strftime("%H:%M") .. "  " })
    window:set_right_status(wezterm.format(cells))
  end)
end

return M
