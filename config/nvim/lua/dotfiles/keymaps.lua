-- Keys. Leader is Space: press it and wait, and which-key lists what follows.
-- Plugin keys live with their plugin (lua/dotfiles/plugins/*.lua).
local map = function(mode, lhs, rhs, desc, opts)
  vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", { desc = desc, silent = true }, opts or {}))
end

-- files and windows
map("n", "<leader>w", "<cmd>write<cr>", "Save")
map("n", "<leader>W", "<cmd>wall<cr>", "Save all")
map("n", "<leader>q", "<cmd>quit<cr>", "Quit window")
map("n", "<leader>Q", "<cmd>quitall<cr>", "Quit Neovim")
map({ "n", "i", "x" }, "<C-s>", "<cmd>write<cr><esc>", "Save")
map("n", "<leader>n", "<cmd>enew<cr>", "New file")
map("n", "<leader>-", "<cmd>split<cr>", "Split below")
map("n", "<leader>|", "<cmd>vsplit<cr>", "Split right")

-- move between windows with Ctrl + h/j/k/l, resize with Ctrl + arrows
map("n", "<C-h>", "<C-w>h", "Window left")
map("n", "<C-j>", "<C-w>j", "Window below")
map("n", "<C-k>", "<C-w>k", "Window above")
map("n", "<C-l>", "<C-w>l", "Window right")
map("n", "<C-Up>", "<cmd>resize +2<cr>", "Taller")
map("n", "<C-Down>", "<cmd>resize -2<cr>", "Shorter")
map("n", "<C-Left>", "<cmd>vertical resize -4<cr>", "Narrower")
map("n", "<C-Right>", "<cmd>vertical resize +4<cr>", "Wider")

-- buffers
map("n", "<S-h>", "<cmd>bprevious<cr>", "Previous buffer")
map("n", "<S-l>", "<cmd>bnext<cr>", "Next buffer")
map("n", "<leader>bd", function()
  -- close the buffer but keep the window (show the previous buffer in it)
  local buf = vim.api.nvim_get_current_buf()
  if vim.bo[buf].modified then
    local ok = vim.fn.confirm("Save changes to " .. vim.fn.bufname(buf) .. "?", "&Yes\n&No\n&Cancel")
    if ok == 1 then vim.cmd.write() elseif ok ~= 2 then return end
  end
  vim.cmd("bprevious")
  if vim.api.nvim_get_current_buf() == buf then vim.cmd.enew() end
  pcall(vim.api.nvim_buf_delete, buf, { force = true })
end, "Close buffer")

-- editing
map("n", "<Esc>", "<cmd>nohlsearch<cr><esc>", "Clear search highlight")
map("x", "<", "<gv", "Indent left (stay selected)")
map("x", ">", ">gv", "Indent right (stay selected)")
map("x", "<A-j>", ":move '>+1<cr>gv=gv", "Move lines down")
map("x", "<A-k>", ":move '<-2<cr>gv=gv", "Move lines up")
map("n", "<A-j>", "<cmd>move .+1<cr>==", "Move line down")
map("n", "<A-k>", "<cmd>move .-2<cr>==", "Move line up")
map("x", "p", '"_dP', "Paste over (keep what was yanked)")
map("n", "n", "nzzzv", "Next match (centred)")
map("n", "N", "Nzzzv", "Previous match (centred)")
map("n", "<C-d>", "<C-d>zz", "Half page down (centred)")
map("n", "<C-u>", "<C-u>zz", "Half page up (centred)")
map("n", "J", "mzJ`z", "Join lines (cursor stays)")
-- j/k move by screen line when a line wraps, unless a count is given (5j)
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", "Down", { expr = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", "Up", { expr = true })

-- code (LSP keys that Neovim has built in: K hover, grn rename, gra actions, grr references,
-- gri implementation, gO symbols, [d ]d diagnostics, Ctrl+S in insert: signature)
map("n", "gd", vim.lsp.buf.definition, "Go to definition")
map("n", "gD", vim.lsp.buf.declaration, "Go to declaration")
map("n", "<leader>cd", vim.diagnostic.open_float, "Diagnostic of this line")
map("n", "<leader>cq", vim.diagnostic.setloclist, "Diagnostics list")
map("n", "<leader>ch", function()
  vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 }), { bufnr = 0 })
end, "Inlay hints on/off")

-- toggles
map("n", "<leader>uw", "<cmd>setlocal wrap!<cr>", "Wrap on/off")
map("n", "<leader>un", function()
  vim.wo.relativenumber = not vim.wo.relativenumber
end, "Relative numbers on/off")
map("n", "<leader>us", "<cmd>setlocal spell!<cr>", "Spelling on/off")
map("n", "<leader>ud", function()
  vim.diagnostic.enable(not vim.diagnostic.is_enabled())
end, "Diagnostics on/off")
map("n", "<leader>ut", "<cmd>DotTheme<cr>", "Pick a dot theme")

-- dotfiles
map("n", "<leader>fc", function()
  vim.cmd.edit(vim.g.dotfiles_nvim .. "/init.lua")
end, "Neovim config")

-- terminal: Esc Esc leaves terminal mode
map("t", "<Esc><Esc>", [[<C-\><C-n>]], "Leave terminal mode")
