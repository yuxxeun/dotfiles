-- The bottom line, no plugin needed:
--   [mode] file ●     branch +1 ~2 -3      errors warnings  lsp  filetype  [line:col  %]
-- Branch and change counts come from gitsigns when it is loaded.
local icons = require("dotfiles.icons")
local M = {}

local mode_names = {
  n = { "NORMAL", "Normal" }, no = { "PENDING", "Normal" }, nt = { "NORMAL", "Normal" },
  i = { "INSERT", "Insert" }, ic = { "INSERT", "Insert" }, ix = { "INSERT", "Insert" },
  v = { "VISUAL", "Visual" }, V = { "V-LINE", "Visual" }, ["\22"] = { "V-BLOCK", "Visual" },
  s = { "SELECT", "Visual" }, S = { "S-LINE", "Visual" }, ["\19"] = { "S-BLOCK", "Visual" },
  R = { "REPLACE", "Replace" }, Rv = { "V-REPLACE", "Replace" },
  c = { "COMMAND", "Command" }, cv = { "EX", "Command" }, r = { "PROMPT", "Command" },
  rm = { "MORE", "Command" }, ["r?"] = { "CONFIRM", "Command" }, ["!"] = { "SHELL", "Terminal" },
  t = { "TERMINAL", "Terminal" },
}

-- rounded ends (Powerline extra symbols in the Nerd Font)
local left_end, right_end = vim.fn.nr2char(0xe0b6), vim.fn.nr2char(0xe0b4)

local function hl(group, text) return "%#" .. group .. "#" .. text end
local function esc(s) return (s:gsub("%%", "%%%%")) end

local function mode()
  local m = mode_names[vim.api.nvim_get_mode().mode] or { vim.api.nvim_get_mode().mode:upper(), "Normal" }
  return hl("StlModeSep" .. m[2], left_end) .. hl("StlMode" .. m[2], " " .. m[1] .. " ") .. hl("StlModeSep" .. m[2], right_end), m[2]
end

local function file()
  local name = vim.fn.expand("%:~:.")
  if name == "" then name = "[No Name]" end
  if vim.bo.buftype == "terminal" then name = icons.terminal .. " terminal" end
  local s = " " .. esc(name)
  if vim.bo.modified then s = s .. hl("StlModified", " " .. icons.modified) end
  if vim.bo.readonly or not vim.bo.modifiable then s = s .. hl("StlModified", " " .. icons.readonly) end
  return hl("StlFile", s .. " ") .. hl("StlFileSep", right_end)
end

local function git()
  local d = vim.b.gitsigns_status_dict
  local head = vim.b.gitsigns_head or (d and d.head)
  if not head or head == "" then return "" end
  local s = hl("StlBranch", "  " .. icons.branch .. " " .. esc(head))
  if d then
    if (d.added or 0) > 0 then s = s .. hl("StlAdded", " +" .. d.added) end
    if (d.changed or 0) > 0 then s = s .. hl("StlChanged", " ~" .. d.changed) end
    if (d.removed or 0) > 0 then s = s .. hl("StlRemoved", " -" .. d.removed) end
  end
  return s
end

local function diagnostics()
  local s = ""
  local sev = vim.diagnostic.severity
  for _, it in ipairs({ { sev.ERROR, "StlError", icons.error }, { sev.WARN, "StlWarn", icons.warn },
                        { sev.INFO, "StlInfo", icons.info }, { sev.HINT, "StlHint", icons.hint } }) do
    local n = #vim.diagnostic.get(0, { severity = it[1] })
    if n > 0 then s = s .. hl(it[2], it[3] .. " " .. n .. " ") end
  end
  return s
end

local function lsp()
  local names = {}
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do table.insert(names, client.name) end
  if #names == 0 then return "" end
  return hl("StlLsp", icons.lsp .. " " .. esc(table.concat(names, ", ")) .. "  ")
end

local function filetype()
  local ft = vim.bo.filetype
  if ft == "" then return "" end
  local icon = ""
  local ok, devicons = pcall(require, "nvim-web-devicons")
  if ok then icon = (devicons.get_icon_by_filetype(ft) or "") .. " " end
  return hl("StlDim", icon .. ft .. "  ")
end

local function position(kind)
  return hl("StlModeSep" .. kind, left_end) .. hl("StlMode" .. kind, " %l:%c  %P ") .. hl("StlModeSep" .. kind, right_end)
end

function M.render()
  local ok, out = pcall(function()
    local m, kind = mode()
    return table.concat({
      m, file(), git(), hl("StlDim", "%="), diagnostics(), lsp(), filetype(), position(kind),
    })
  end)
  return ok and out or "%f"
end

function M.setup()
  vim.o.statusline = "%!v:lua.require'dotfiles.statusline'.render()"
  -- redraw when git or diagnostics change, not only on cursor moves
  vim.api.nvim_create_autocmd({ "DiagnosticChanged", "LspAttach", "LspDetach" }, {
    group = vim.api.nvim_create_augroup("dotfiles_statusline", { clear = true }),
    callback = function() vim.cmd.redrawstatus() end,
  })
  vim.api.nvim_create_autocmd("User", {
    group = "dotfiles_statusline",
    pattern = "GitSignsUpdate",
    callback = function() vim.cmd.redrawstatus() end,
  })
end

return M
