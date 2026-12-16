-- Nerd Font icons, written as code points (these glyphs sit in Unicode's private area, which
-- some editors and tools drop when copying text). Needs a Nerd Font: JetBrainsMono Nerd Font.
local c = vim.fn.nr2char
return {
  error = c(0xf057), warn = c(0xf071), info = c(0xf05a), hint = c(0xf0eb),
  fold_open = c(0xf47c), fold_closed = c(0xf460),
  branch = c(0xe725), added = c(0xf457), changed = c(0xf459), removed = c(0xf458),
  lsp = c(0xf085), modified = c(0x25cf), readonly = c(0xf023), file = c(0xf15b),
  terminal = c(0xf489), vim = c(0xe62b), clock = c(0xf017), lines = c(0xf0c9),
}
