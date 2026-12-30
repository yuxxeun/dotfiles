-- dotfiles · cmd.exe (loaded by Clink: `clink installscripts <dotfiles>\shell`)
-- (Not named clink.lua: Clink skips a script with that name.)
-- Same prompt, aliases and greeting as bash / PowerShell.
local dot = os.getenv("DOTFILES") or (os.getenv("USERPROFILE") .. "\\dotfiles")
-- version managers first: mise's shims (node, python, ... per project) and Corepack's pnpm (dotfiles\bin)
do
  local lad = os.getenv("LOCALAPPDATA") or ""
  for _, d in ipairs({ lad .. "\\dotfiles\\bin", lad .. "\\mise\\shims" }) do
    if os.isdir(d) then
      local parts = { d }
      for part in (os.getenv("PATH") or ""):gmatch("[^;]+") do
        if part:lower() ~= d:lower() then table.insert(parts, part) end
      end
      os.setenv("PATH", table.concat(parts, ";"))
    end
  end
end
-- prompt config with the `dot theme` palette (generated copy; bash/PowerShell/dot apply refresh it)
local themed = (os.getenv("LOCALAPPDATA") or "") .. "\\dotfiles\\starship.toml"
local tf = io.open(themed, "r")
if tf then tf:close(); os.setenv("STARSHIP_CONFIG", themed)
else os.setenv("STARSHIP_CONFIG", dot .. "\\config\\starship.toml") end
if not os.getenv("STARSHIP_LOG") then os.setenv("STARSHIP_LOG", "error") end   -- no [WARN] lines above the prompt

-- no bell (Windows Terminal flashes the screen on it) when Tab or a key does nothing
if rl and rl.setvariable then rl.setvariable("bell-style", "none") end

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
  -- your own photo (not in git), in the version made for this terminal's cell shape
  local tp = (os.getenv("TERM_PROGRAM") or ""):lower()
  local term = (tp == "hyper" or tp == "vscode" or tp == "wezterm" or tp == "mintty") and tp or "wt"
  local logo, size = dot .. "\\fastfetch\\logo.local." .. term .. ".txt", ""
  local f = io.open(logo, "r")
  if not f then logo = dot .. "\\fastfetch\\logo.local.txt"; f = io.open(logo, "r") end
  if f then
    f:close()
    local w, h = 28, 13   -- size written by photo2logo.py
    local sf = io.open((logo:gsub("%.txt$", ".size")), "r")
    if sf then w, h = sf:read("*n", "*n"); sf:close() end
    size = " --logo-width " .. (w or 28) .. " --logo-height " .. (h or 13)
  else
    -- the default logo, drawn for this terminal's cell shape
    logo = dot .. "\\fastfetch\\logo." .. term .. ".txt"
    local df = io.open(logo, "r")
    if df then df:close() else logo = dot .. "\\fastfetch\\logo.txt" end
  end
  os.execute('fastfetch -c "' .. dot .. '\\fastfetch\\config.jsonc" --logo "' .. logo .. '"' .. size)
  -- "dotfiles has updates" note, from a check that runs in the background at most once a day
  local uf = io.open((os.getenv("LOCALAPPDATA") or "") .. "\\dotfiles\\update.txt", "r")
  local ut, un = 0, 0
  if uf then ut, un = uf:read("*n", "*n"); uf:close() end
  ut, un = tonumber(ut) or 0, tonumber(un) or 0
  if un > 0 then
    io.write("\27[33m  \243\176\154\176  dotfiles: " .. un .. " update baru di GitHub. Jalankan: dot update\27[0m\n\n")
  end
  -- stack updates waiting (dot stack auto), written by the same daily check
  local sf = io.open((os.getenv("LOCALAPPDATA") or "") .. "\\dotfiles\\stack-updates.txt", "r")
  if sf then
    local sn, sl = (sf:read("*l") or ""):match("^(%d+)%s+(.*)$")
    sf:close()
    if sn and tonumber(sn) > 0 then
      io.write("\27[33m  \243\176\154\176  stack: update " .. sl .. ". Jalankan: dot stack upgrade\27[0m\n\n")
    end
  end
  if os.time() - ut > 86400 then
    os.execute('start "" /b powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' .. dot .. '\\scripts\\update-check.ps1" >nul 2>&1')
  end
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

-- fzf, same keys as bash and PowerShell: Ctrl+R history, Ctrl+T insert a file, Alt+C cd into a folder.
-- fzf draws on the console itself, so io.popen only collects the chosen line.
local fzf_opts = '--height 40% --layout=reverse --border=rounded --info=inline'

local function fzf_pick(args, input_file)
  local cmd = 'fzf ' .. fzf_opts .. ' ' .. args
  if input_file then cmd = cmd .. ' < "' .. input_file .. '"' end
  local p = io.popen('2>nul ' .. cmd)
  if not p then return nil end
  local out = p:read("*a") or ""
  p:close()
  out = out:gsub("[\r\n]+$", "")
  if out == "" then return nil end
  return out
end

local function quote(s) if s:find("[ &()%^]") then return '"' .. s .. '"' end return s end

-- Ctrl+R: pick a command from Clink's history (newest first, no repeats); replaces the line
function dotfiles_fzf_history(rl_buffer)
  local state = os.getenv("=clink.profile") or ((os.getenv("LOCALAPPDATA") or "") .. "\\clink")
  local h = io.open(state .. "\\clink_history", "r")
  if not h then return end
  local lines = {}
  for l in h:lines() do if l ~= "" and l:sub(1, 1) ~= "|" then lines[#lines + 1] = l end end
  h:close()
  local tmp = (os.getenv("TEMP") or ".") .. "\\dotfiles-fzf-history.txt"
  local w = io.open(tmp, "w")
  if not w then return end
  local seen = {}
  for i = #lines, 1, -1 do
    if not seen[lines[i]] then seen[lines[i]] = true; w:write(lines[i], "\n") end
  end
  w:close()
  local q = rl_buffer:getbuffer()
  local args = '--scheme=history --prompt="history> "'
  if q ~= "" and not q:find('"') then args = args .. ' --query "' .. q .. '"' end
  local pick = fzf_pick(args, tmp)
  os.remove(tmp)
  if pick then
    rl_buffer:beginundogroup()
    rl_buffer:remove(1, rl_buffer:getlength() + 1)
    rl_buffer:insert(pick)
    rl_buffer:endundogroup()
  end
  rl_buffer:refreshline()
end

-- Ctrl+T: insert files/folders under the current folder at the cursor
function dotfiles_fzf_file(rl_buffer)
  local pick = fzf_pick('--walker=file,dir,follow,hidden --walker-skip=.git,node_modules --prompt="file> "')
  if pick then rl_buffer:insert(quote(pick)) end
  rl_buffer:refreshline()
end

-- Alt+C: pick a folder below this one and go there
function dotfiles_fzf_cd(rl_buffer)
  local pick = fzf_pick('--walker=dir,follow,hidden --walker-skip=.git,node_modules --prompt="cd> "')
  if pick then
    rl_buffer:remove(1, rl_buffer:getlength() + 1)
    rl_buffer:insert('cd /d "' .. pick .. '"')
    rl_buffer:refreshline()
    if rl.invokecommand then rl.invokecommand("accept-line") end
  else
    rl_buffer:refreshline()
  end
end

if rl and rl.setbinding then
  rl.setbinding([["\C-r"]], [["luafunc:dotfiles_fzf_history"]])
  rl.setbinding([["\C-t"]], [["luafunc:dotfiles_fzf_file"]])
  rl.setbinding([["\ec"]], [["luafunc:dotfiles_fzf_cd"]])
end