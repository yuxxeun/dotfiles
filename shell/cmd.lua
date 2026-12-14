-- dotfiles · cmd.exe (loaded by Clink: `clink installscripts <dotfiles>\shell`)
-- (Not named clink.lua: Clink skips a script with that name.)
-- Same prompt, aliases and greeting as bash / PowerShell.
local dot = os.getenv("DOTFILES") or (os.getenv("USERPROFILE") .. "\\dotfiles")
os.setenv("STARSHIP_CONFIG", dot .. "\\config\\starship.toml")

-- UTF-8 console so icons render
os.execute("chcp 65001 >nul")

-- Aliases (doskey macros)
os.execute('doskey /macrofile="' .. dot .. '\\shell\\aliases.doskey"')

-- `~`, `cd ~` and `cd ~/projects` like bash and PowerShell: cmd doesn't know ~, so rewrite the line
-- to `cd /d "%USERPROFILE%\projects"` before it runs (/d also switches drive, e.g. from D:).
function dotfiles_cd_home(line)
  local lead, path = line:match("^(%s*)[cC][dD]%s+~([^&|<>]*)$")
  if not lead then lead, path = line:match("^(%s*)~([^&|<>%s]*)%s*$") end
  if not lead then return nil end
  path = path:gsub("%s+$", ""):gsub("/", "\\")
  if path ~= "" and path:sub(1, 1) ~= "\\" then return nil end   -- ~user isn't a thing on Windows
  return lead .. 'cd /d "%USERPROFILE%' .. path .. '"'
end
if clink and clink.onfilterinput then
  clink.onfilterinput(function(line) return dotfiles_cd_home(line) end)
end

-- Greeting once per window. DOTFILES_GREETED is inherited, so a window opened with
-- `start` would skip it: also greet when cmd's banner sits on the first line,
-- which only happens in a brand-new window (a nested `cmd` prints it lower down).
local function fresh_window()
  if not (console and console.getlinetext) then return false end
  return (console.getlinetext(1) or ""):find("^Microsoft Windows %[") ~= nil
end
local greeted = os.getenv("DOTFILES_GREETED")
if not greeted or greeted == "" or fresh_window() then
  os.setenv("DOTFILES_GREETED", "1")
  -- wipe cmd's "Microsoft Windows [Version...]" banner, however cmd was started
  io.write("\27[2J\27[3J\27[H")
  io.flush()
  local logo, size = dot .. "\\fastfetch\\logo.local.txt", ""   -- your own photo, not in git
  local f = io.open(logo, "r")
  if f then
    f:close()
    local w, h = 28, 13   -- size written by photo2logo.py
    local sf = io.open(dot .. "\\fastfetch\\logo.local.size", "r")
    if sf then w, h = sf:read("*n", "*n"); sf:close() end
    size = " --logo-width " .. (w or 28) .. " --logo-height " .. (h or 13)
  else
    logo = dot .. "\\fastfetch\\logo.txt"
  end
  os.execute('fastfetch -c "' .. dot .. '\\fastfetch\\config.jsonc" --logo "' .. logo .. '"' .. size)
end

-- Starship prompt. `starship init cmd` is a process (~300 ms), so its output is cached;
-- install.ps1 (dot update / dot apply) clears the cache, e.g. after a starship update.
local cache = (os.getenv("LOCALAPPDATA") or "") .. "\\dotfiles\\cache\\starship.lua"
local f = io.open(cache, "r")
local code = f and f:read("*a")
if f then f:close() end
if not code or #code == 0 then
  local init = io.popen("starship init cmd")
  code = init and init:read("*a")
  if init then init:close() end
  if code and #code > 0 then
    os.execute('mkdir "' .. cache:match("^(.*)\\") .. '" 2>nul')
    local w = io.open(cache, "w")
    if w then w:write(code); w:close() end
  end
end
if code and #code > 0 then load(code)() end
