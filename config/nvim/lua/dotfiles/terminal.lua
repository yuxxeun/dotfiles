-- A floating terminal that keeps running while hidden: Ctrl+\ shows and hides it (also from
-- inside it), so a dev server or a test watcher can run next to the code.
-- :DotTerm <cmd> runs a command in a fresh one, e.g. :DotTerm dot doctor
local M = {}
local state = { buf = nil, win = nil }

local function size()
  local cols, lines = vim.o.columns, vim.o.lines
  local w = math.floor(cols * 0.85)
  local h = math.floor(lines * 0.8)
  return { relative = "editor", width = w, height = h, col = math.floor((cols - w) / 2),
           row = math.floor((lines - h) / 2) - 1, style = "minimal", border = "rounded",
           title = " " .. require("dotfiles.icons").terminal .. " terminal ", title_pos = "center" }
end

local function open(cmd)
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) or cmd then
    state.buf = vim.api.nvim_create_buf(false, true)
    vim.bo[state.buf].bufhidden = "hide"
    state.new = true
  end
  state.win = vim.api.nvim_open_win(state.buf, true, size())
  vim.wo[state.win].winhighlight = "NormalFloat:Normal,FloatBorder:DotTermBorder"
  if state.new then
    state.new = false
    vim.fn.jobstart(cmd or vim.o.shell, {
      term = true,
      on_exit = function()
        -- a shell that exits closes its window; a command keeps its output on screen
        if not cmd and state.win and vim.api.nvim_win_is_valid(state.win) then
          vim.api.nvim_win_close(state.win, true)
          state.buf = nil
        end
      end,
    })
  end
  vim.cmd.startinsert()
end

function M.toggle(cmd)
  if state.win and vim.api.nvim_win_is_valid(state.win) then
    vim.api.nvim_win_hide(state.win)
    state.win = nil
  else
    open(cmd)
  end
end

function M.setup()
  vim.keymap.set({ "n", "t" }, "<C-\\>", function() M.toggle() end, { desc = "Terminal (floating)" })
  vim.keymap.set("n", "<leader>tt", function() M.toggle() end, { desc = "Terminal (floating)" })
  vim.keymap.set("n", "<leader>tb", "<cmd>botright 12split | terminal<cr>", { desc = "Terminal below" })
  vim.api.nvim_create_user_command("DotTerm", function(o)
    if state.win and vim.api.nvim_win_is_valid(state.win) then vim.api.nvim_win_hide(state.win) end
    open(o.args ~= "" and o.args or nil)
  end, { nargs = "*", complete = "shellcmd", desc = "Run a command in the floating terminal" })
  -- the window follows the editor's size
  vim.api.nvim_create_autocmd("VimResized", {
    group = vim.api.nvim_create_augroup("dotfiles_terminal", { clear = true }),
    callback = function()
      if state.win and vim.api.nvim_win_is_valid(state.win) then vim.api.nvim_win_set_config(state.win, size()) end
    end,
  })
end

return M
