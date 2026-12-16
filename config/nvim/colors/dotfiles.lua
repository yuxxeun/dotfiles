-- :colorscheme dotfiles — the colours of `dot theme` (see lua/dotfiles/theme.lua)
package.loaded["dotfiles.theme"] = nil   -- pick up edits on :colorscheme dotfiles
require("dotfiles.theme").apply()
