-- dotfiles · cmd.exe (loaded by Clink: `clink installscripts <dotfiles>\cmd`)
-- Same prompt, aliases and greeting as bash / PowerShell.
local dot = os.getenv("DOTFILES") or (os.getenv("USERPROFILE") .. "\\dotfiles")
os.setenv("STARSHIP_CONFIG", dot .. "\\starship\\starship.toml")

-- UTF-8 console so icons render
os.execute("chcp 65001 >nul")

-- Aliases (doskey macros)
os.execute('doskey /macrofile="' .. dot .. '\\cmd\\aliases.doskey"')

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

-- Starship prompt
local init = io.popen("starship init cmd")
if init then
  local code = init:read("*a")
  init:close()
  if code and #code > 0 then load(code)() end
end
