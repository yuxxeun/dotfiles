-- The colours of `dot theme`: config/themes.json, the theme named in config/theme.local
-- (Catppuccin Mocha when there is none). Every theme uses Catppuccin's colour names
-- (base, text, mauve, ...), so one colour scheme fits all of them.
local M = {}

local function repo()
  local env = vim.env.DOTFILES
  if env and env ~= "" then return (env:gsub("\\", "/")) end
  -- config/nvim/ -> the repo two folders up
  return (vim.g.dotfiles_nvim or ""):gsub("/config/nvim$", "")
end

M.dir = repo()
M.themes_file = M.dir .. "/config/themes.json"
M.local_file = M.dir .. "/config/theme.local"

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end

-- all themes, in file order: { key, name, label, dark }
function M.list()
  local raw = read(M.themes_file)
  if not raw then return {} end
  local ok, all = pcall(vim.json.decode, raw)
  if not ok or type(all) ~= "table" then return {} end
  local out = {}
  -- vim.json loses the key order; the file's own order (dark and light grouped) reads better
  for key in raw:gmatch('\n  "([%w%-]+)"%s*:%s*{') do
    local t = all[key]
    if t then
      local label = t.scheme and t.label or ("Catppuccin " .. (t.label or key))
      table.insert(out, { key = key, name = t.name or key, label = label, dark = t.dark ~= false })
    end
  end
  return out
end

function M.current_key()
  local s = read(M.local_file)
  return s and vim.trim(s):match("^[^\r\n]*"):lower() or "mocha"
end

-- the palette: { key, name, dark, base, text, mauve, ... }
function M.get()
  local raw = read(M.themes_file)
  local all = raw and select(2, pcall(vim.json.decode, raw))
  if type(all) ~= "table" then all = {} end
  local key = M.current_key()
  local t = all[key] or all.mocha
  if not t then key = "mocha"; t = M.fallback end
  local p = { key = key, dark = t.dark ~= false }
  for k, v in pairs(t) do
    if k ~= "dark" then p[k] = v end
  end
  return p
end

-- mix two #rrggbb colours: amount 0 = a, 1 = b
function M.blend(a, b, amount)
  local function rgb(h) return tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16) end
  local ar, ag, ab = rgb(a)
  local br, bg, bb = rgb(b)
  local function mix(x, y) return math.floor(x + (y - x) * amount + 0.5) end
  return string.format("#%02x%02x%02x", mix(ar, br), mix(ag, bg), mix(ab, bb))
end

-- used when themes.json can't be read: Catppuccin Mocha
M.fallback = {
  name = "Mocha", dark = true,
  rosewater = "#f5e0dc", flamingo = "#f2cdcd", pink = "#f5c2e7", mauve = "#cba6f7", red = "#f38ba8",
  maroon = "#eba0ac", peach = "#fab387", yellow = "#f9e2af", green = "#a6e3a1", teal = "#94e2d5",
  sky = "#89dceb", sapphire = "#74c7ec", blue = "#89b4fa", lavender = "#b4befe", text = "#cdd6f4",
  subtext1 = "#bac2de", subtext0 = "#a6adc8", overlay2 = "#9399b2", overlay1 = "#7f849c",
  overlay0 = "#6c7086", surface2 = "#585b70", surface1 = "#45475a", surface0 = "#313244",
  base = "#1e1e2e", mantle = "#181825", crust = "#11111b",
}

return M
