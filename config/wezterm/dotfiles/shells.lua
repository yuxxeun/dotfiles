-- Which shell a new tab runs, and the launcher menu (Ctrl+Shift+O) with the others.
local repo = require("dotfiles.repo")
local M = {}

local pf = os.getenv("ProgramFiles") or "C:\\Program Files"

-- Where the shells are: install.ps1 writes what `Get-Command` finds to
-- %LOCALAPPDATA%\dotfiles\shells.txt (pwsh=..., bash=..., nvim=...). Lua can't see every kind
-- of file itself (PowerShell from the Microsoft Store is a link io.open can't open, and WezTerm's
-- own file functions can't run while this module loads), so the usual places are only a fallback.
local found = {}
do
  local f = io.open((os.getenv("LOCALAPPDATA") or "") .. "\\dotfiles\\shells.txt", "r")
  if f then
    for line in f:lines() do
      local k, v = line:match("^%s*(%w+)%s*=%s*(.-)%s*$")
      if k and v ~= "" then found[k] = v end
    end
    f:close()
  end
end

local function first(paths)
  for _, p in ipairs(paths) do if p and repo.exists(p) then return p end end
end

M.pwsh = found.pwsh or first({ pf .. "\\PowerShell\\7\\pwsh.exe" })
M.bash = found.bash or first({ pf .. "\\Git\\bin\\bash.exe" })
M.nvim = found.nvim or first({ pf .. "\\Neovim\\bin\\nvim.exe" })
M.powershell = (os.getenv("SystemRoot") or "C:\\Windows") .. "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
M.cmd = (os.getenv("ComSpec") or "cmd.exe")

function M.apply(config)
  -- PowerShell 7 when installed, else Windows PowerShell. -NoLogo: the greeting is ours.
  config.default_prog = { M.pwsh or M.powershell, "-NoLogo" }
  config.default_cwd = os.getenv("USERPROFILE")

  local menu = {}
  if M.pwsh then table.insert(menu, { label = "PowerShell", args = { M.pwsh, "-NoLogo" } }) end
  table.insert(menu, { label = "Windows PowerShell", args = { M.powershell, "-NoLogo" } })
  if M.bash then table.insert(menu, { label = "Git Bash", args = { M.bash, "--login", "-i" } }) end
  table.insert(menu, { label = "Command Prompt (Clink)", args = { M.cmd } })
  if M.pwsh then
    table.insert(menu, { label = "dot doctor", args = { M.pwsh, "-NoLogo", "-NoExit", "-Command", "dot doctor" } })
  end
  if M.nvim then table.insert(menu, { label = "Neovim", args = { M.nvim } }) end
  config.launch_menu = menu
end

return M
