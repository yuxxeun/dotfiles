-- Start screen: `nvim` without a file shows the dotfiles devil (fastfetch/logo.<terminal>.txt,
-- the same drawing as the greeting, sized for this terminal) and a short menu.
local M = {}

local items = {
  { key = "f", label = "Find file", short = "Find", run = "Telescope find_files", plain = "edit ." },
  { key = "r", label = "Recent files", short = "Recent", run = "Telescope oldfiles", plain = "browse oldfiles" },
  { key = "g", label = "Find text", short = "Grep", run = "Telescope live_grep", plain = "" },
  { key = "n", label = "New file", short = "New", run = "enew", plain = "enew" },
  { key = "e", label = "Files here", short = "Files", run = "Oil", plain = "edit ." },
  { key = "c", label = "Neovim config", short = "Config", run = "lua vim.cmd.edit(vim.g.dotfiles_nvim .. '/init.lua')" },
  { key = "t", label = "Theme", short = "Theme", run = "DotTheme" },
  { key = "l", label = "Plugins", short = "Plugins", run = "Lazy", plain = "" },
  { key = "q", label = "Quit", short = "Quit", run = "qa" },
}

-- the terminal Neovim runs in, as the shells name it
local function terminal()
  local p = (vim.env.TERM_PROGRAM or ""):lower()
  for _, t in ipairs({ "hyper", "vscode", "wezterm", "mintty" }) do
    if p == t then return t end
  end
  return "wt"
end

-- the logo file: lines of { text, highlight group } pieces, from its colour escapes
local function load_logo()
  local dir = require("dotfiles.palette").dir .. "/fastfetch/"
  local f = io.open(dir .. "logo." .. terminal() .. ".txt", "r") or io.open(dir .. "logo.txt", "r")
  if not f then return {} end
  local groups, rows = {}, {}
  local function group(fg, bg)
    local name = "DotLogo_" .. (fg or "none"):sub(2) .. "_" .. (bg or "none"):sub(2)
    if not groups[name] then
      vim.api.nvim_set_hl(0, name, { fg = fg, bg = bg })
      groups[name] = true
    end
    return name
  end
  for line in f:lines() do
    local pieces, fg, bg, i = {}, nil, nil, 1
    while i <= #line do
      local s, e, codes = line:find("^\27%[([%d;]*)m", i)
      if s then
        local p = vim.split(codes, ";", { trimempty = true })
        local j = 1
        while j <= #p do
          local n = tonumber(p[j])
          if n == 0 or not n then fg, bg = nil, nil
          elseif (n == 38 or n == 48) and p[j + 1] == "2" then
            local hex = string.format("#%02x%02x%02x", tonumber(p[j + 2]), tonumber(p[j + 3]), tonumber(p[j + 4]))
            if n == 38 then fg = hex else bg = hex end
            j = j + 4
          end
          j = j + 1
        end
        i = e + 1
      else
        -- one character (UTF-8: 1 to 4 bytes)
        local len = line:byte(i) >= 240 and 4 or line:byte(i) >= 224 and 3 or line:byte(i) >= 192 and 2 or 1
        table.insert(pieces, { line:sub(i, i + len - 1), (fg or bg) and group(fg, bg) or nil })
        i = i + len
      end
    end
    table.insert(rows, pieces)
  end
  f:close()
  return rows
end

local function draw(buf)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local win = vim.fn.bufwinid(buf)
  if win == -1 then return end
  local width, height = vim.api.nvim_win_get_width(win), vim.api.nvim_win_get_height(win)
  local logo = load_logo()
  local v = vim.version()
  local title = string.format("dotfiles  ·  Neovim %d.%d.%d  ·  %s", v.major, v.minor, v.patch, vim.g.dotfiles_theme or "")

  -- the menu in one line, for a window too short for the list (the default 125 x 20 one)
  local row, row_marks = "", {}
  for _, it in ipairs(items) do
    if row ~= "" then row = row .. "   " end
    table.insert(row_marks, { #row, #row + 3, "DotStartKey" })
    row = row .. "[" .. it.key .. "] " .. it.short
    table.insert(row_marks, { #row - #it.short, #row, "DotStartItem" })
  end
  local menu = {}
  for _, it in ipairs(items) do table.insert(menu, string.format("[%s]  %s", it.key, it.label)) end

  -- three layouts, the biggest that fits: devil + title + list, devil + one-line menu, title + list
  local layout
  if #logo > 0 and height >= #logo + 4 + #menu then layout = "full"
  elseif #logo > 0 and height >= #logo + 2 and width >= vim.fn.strdisplaywidth(row) then layout = "compact"
  else layout = "list" end
  if layout == "list" then logo = {} end

  local logo_w = 0
  for _, r in ipairs(logo) do logo_w = math.max(logo_w, #r) end
  local total = layout == "full" and #logo + 4 + #menu or layout == "compact" and #logo + 2 or 2 + #menu
  local top = math.max(0, math.floor((height - total) / 2))
  local function pad(w) return string.rep(" ", math.max(0, math.floor((width - w) / 2))) end

  local lines, marks = {}, {}
  for _ = 1, top do table.insert(lines, "") end
  local pad_logo = pad(logo_w)
  for _, r in ipairs(logo) do
    local text, col = pad_logo, #pad_logo
    for _, piece in ipairs(r) do
      if piece[2] then table.insert(marks, { #lines, col, col + #piece[1], piece[2] }) end
      text = text .. piece[1]
      col = col + #piece[1]
    end
    table.insert(lines, text)
  end

  local cursor
  if layout == "compact" then
    table.insert(lines, "")
    local p = pad(vim.fn.strdisplaywidth(row))
    for _, m in ipairs(row_marks) do table.insert(marks, { #lines, #p + m[1], #p + m[2], m[3] }) end
    cursor = { #lines + 1, #p + 1 }
    table.insert(lines, p .. row)
  else
    if layout == "full" then table.insert(lines, ""); table.insert(lines, "") end
    local p = pad(vim.fn.strdisplaywidth(title))
    table.insert(marks, { #lines, #p, #p + #title, "DotStartTitle" })
    table.insert(lines, p .. title)
    table.insert(lines, "")
    local pm = pad(22)
    cursor = { #lines + 1, #pm + 1 }
    for _, m in ipairs(menu) do
      table.insert(marks, { #lines, #pm, #pm + 3, "DotStartKey" })
      table.insert(marks, { #lines, #pm + 3, #pm + #m, "DotStartItem" })
      table.insert(lines, pm .. m)
    end
  end

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  local ns = vim.api.nvim_create_namespace("dotfiles_start")
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for _, m in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
  pcall(vim.api.nvim_win_set_cursor, win, cursor)   -- on the menu
end

function M.open()
  local buf = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].buflisted = false
  vim.bo[buf].filetype = "dotfiles-start"
  for opt, val in pairs({ number = false, relativenumber = false, list = false, signcolumn = "no",
                          cursorline = false, foldcolumn = "0", colorcolumn = "", spell = false, wrap = false }) do
    vim.wo[win][0][opt] = val
  end

  vim.api.nvim_set_hl(0, "DotStartTitle", { link = "Title", default = true })
  vim.api.nvim_set_hl(0, "DotStartKey", { link = "Keyword", default = true })
  vim.api.nvim_set_hl(0, "DotStartItem", { link = "Normal", default = true })

  for _, it in ipairs(items) do
    vim.keymap.set("n", it.key, function()
      local cmd = it.run
      -- plugin commands fall back to plain Neovim when the plugin is not there
      if it.plain and vim.fn.exists(":" .. cmd:match("^%S+")) ~= 2 then cmd = it.plain end
      if cmd ~= "" then vim.cmd(cmd) end
    end, { buffer = buf, nowait = true, silent = true, desc = it.label })
  end
  vim.keymap.set("n", "<CR>", function()
    -- the entry under the cursor (in the one-line menu: the nearest [key] at or before it)
    local line, col = vim.api.nvim_get_current_line(), vim.api.nvim_win_get_cursor(0)[2] + 1
    local key
    for s0, k in line:gmatch("()%[(%w)%]") do
      if s0 <= col or not key then key = k end
    end
    if key then vim.api.nvim_feedkeys(key, "m", false) end
  end, { buffer = buf, silent = true })

  draw(buf)
  local group = vim.api.nvim_create_augroup("dotfiles_start", { clear = true })
  vim.api.nvim_create_autocmd({ "VimResized", "WinResized", "ColorScheme" }, {
    group = group,
    callback = function()
      if vim.api.nvim_buf_is_valid(buf) then draw(buf) else return true end
    end,
  })
end

function M.setup()
  vim.api.nvim_create_autocmd("VimEnter", {
    group = vim.api.nvim_create_augroup("dotfiles_start_open", { clear = true }),
    once = true,
    callback = function()
      -- only for a plain `nvim`: no file, nothing read from stdin, an empty buffer
      if vim.fn.argc() > 0 or vim.fn.line2byte(vim.fn.line("$")) ~= -1 or vim.bo.modified then return end
      if vim.o.insertmode or not vim.o.modifiable then return end
      for _, a in ipairs(vim.v.argv) do if a == "-" or a:match("^%+") then return end end
      M.open()
    end,
  })
  vim.api.nvim_create_user_command("DotStart", function()
    vim.cmd.enew()
    M.open()
  end, { desc = "The start screen" })
end

return M
