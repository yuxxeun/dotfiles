# dotfiles

[![CI](https://github.com/yuxxeun/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/yuxxeun/dotfiles/actions/workflows/ci.yml)
[![Upstream themes](https://github.com/yuxxeun/dotfiles/actions/workflows/upstream.yml/badge.svg)](https://github.com/yuxxeun/dotfiles/actions/workflows/upstream.yml)

My Windows terminal setup. A calm colour theme of your choice, JetBrains Mono Nerd Font, a Starship prompt and a
fastfetch greeting, the same in Windows Terminal, Git Bash, PowerShell, cmd and VS Code.

![preview](img/preview.png)

## Install

PowerShell, no admin needed:

```powershell
irm https://raw.githubusercontent.com/yuxxeun/dotfiles/main/bootstrap.ps1 | iex
```

It installs Git if needed, clones this repo to `~\dotfiles` and runs `install.ps1`.
Reopen Windows Terminal when it's done. Needs Windows 10/11 with winget.

<details>
<summary>Manual install</summary>

```powershell
git clone https://github.com/yuxxeun/dotfiles $HOME\dotfiles
powershell -ExecutionPolicy Bypass -File $HOME\dotfiles\install.ps1
```

The folder can be anywhere. Flags: `-SkipPackages`, `-SkipFont`, `-SkipTerminal`, `-Stacks node,bun`.

</details>

## What you get

- **Apps** from [`packages/core.txt`](packages/core.txt): starship, fastfetch, eza, bat, fzf, zoxide, clink, just, Neovim, WezTerm, and more
- **Font** for your user and for all users, so admin windows show icons too
- **One prompt** in bash, PowerShell 5.1/7 and cmd, with the same aliases and greeting (and Tab completion for `dot` in cmd)
- **One theme** in Windows Terminal, WezTerm, the Git Bash window, the classic console, VS Code, Hyper and Neovim, from one palette
- **Neovim** set up in Lua: find files, git signs, language servers, completion, a floating terminal
- **WezTerm** set up in Lua, as a second terminal next to Windows Terminal
- **Git** defaults and aliases ([`config/gitconfig`](config/gitconfig)), plus a name/email per folder
- **Language stacks** if you want them: the installer asks once, `dot stack` adds more later

Files it replaces are backed up as `*.bak-<timestamp>` (the first one and the newest three are kept). Your VS Code settings are kept, apart from the
keys in [`config/vscode.json`](config/vscode.json).

## Commands

Run `dot` from any folder to see every task. The ones you'll use:

| Command | Does |
|---|---|
| `dot update` | pull the latest version and apply it |
| `dot apply` | apply your edits (or after moving the folder) |
| `dot doctor` | check that everything is in place |
| `dot theme nord` | switch the colour theme: 29 to pick from, dark and light (`dot theme` shows them) |
| `dot theme-check` | are the theme colours still what Catppuccin and Omarchy ship? |
| `dot upgrade` | update the managed apps with winget |
| `dot clean` | free disk space: package caches, old temp files, Recycle Bin (asks first) |
| `dot edit prompt` | open a config: `prompt`, `theme`, `info`, `bash`, `pwsh`, `cmd`, `nvim`, `wezterm`, ... |
| `dot font-size 15` | font size on this machine (`auto` fits the screen, the default) |
| `dot window-size 125x20` | size new windows open at, in characters (the default; same on every screen) |
| `dot logo <image>` | turn a photo into a pixel-art greeting logo: pick a style from previews |
| `dot logo-redo` | remake the photo logo (same photo and options; `--style pico8` to switch style) |
| `dot logo-reset` | back to the default logo |
| `dot stack` | pick language stacks and their versions in a menu (`dot stack node@22 bun` without one, `dot stack rm bun`) |
| `dot identity` | git name/email, see below |
| `dot git-clean` | delete merged or gone branches in the current repo |
| `dot add-app <id> <cmd>` | install an app with winget and keep it in the list |
| `dot uninstall` | put everything back the way it was (asks first) |

Aliases: `ls` `ll` `la` `tree` (eza), `cat` (bat), `z` (zoxide), `Ctrl+R` `Ctrl+T` `Alt+C` (fzf, in cmd too), `g` (git), `lg` (lazygit), `ff`, `myip`, `weather`.

## Stacks

`node` (+ pnpm) · `bun` · `deno` · `python` (+ uv) · `go` · `rust` · `cpp` · `java` · `dotnet` · `php` · `ruby` · `zig` ·
`tools` (gh, ripgrep, fd, jq, lazygit, delta) · `docker`. What you pick is remembered on this machine and
`dot update` keeps it installed. Edit the list with `dot edit stacks`.

**Anything else, by name.** Not in the list? Type it: the name is looked up in winget, and without a version
you get the newest stable one. In the menu, tick *other* and type the names there.

```powershell
dot stack elixir                   # newest stable
dot stack postgresql@16 postman    # a version for one, the newest of the other
dot stack Notepad++.Notepad++      # an exact winget id
```

When several apps fit, a menu asks which one. They are kept like any stack (`list`, `upgrade`, `rm`, `dot doctor`), in
`packages/custom.local` on this machine. What winget doesn't have, such as Kotlin's compiler, can't be installed this way.

**Versions.** `dot stack` opens a menu: tick the stacks with the arrow keys and Space, then choose
*pick a line / version* to say which Node, Python, Bun, pnpm, ... you want. Two steps per app:

- **Release line**: Node `LTS` `24` `22` `20` `current`, Python `3.15`…`3.12`, Java `25` `27` `26` `21` `17` `11`,
  .NET `10` `11` `9` `8`, PHP `8.6`…`8.3`, Ruby `4.0` `3.4` `3.3`. `dot upgrade` keeps it up to date within that line.
- **Version**: every version is listed, newest first; type to search (`22.1` finds 22.19.0, 22.1.0, ...).
  *newest* follows updates; an exact one such as Bun `1.2.23` stays put on `dot upgrade`.

Version lists are cached for a day and fetched in parallel while you answer the menus.

**A version per project (mise).** By default winget installs one Node, one Python, ... for the whole
machine. Switch to [mise](https://mise.jdx.dev) and node, python, bun, deno, go, java and zig follow the
folder you are in: `.nvmrc`, `.node-version`, `.python-version` or `mise.toml`.

```powershell
dot stack manager mise             # once; the menu also asks
dot stack node@22                  # the default (mise use -g node@22)
cd my-old-app; mise use node@20    # this folder only (writes mise.toml)
```

New terminals put mise's shims first on PATH, before a Node from winget. `dot doctor` says when another
copy still comes first.

**pnpm through Corepack.** pnpm comes from Corepack, so a project's `"packageManager": "pnpm@9.15.0"` in
`package.json` decides its pnpm. `dot stack pnpm@9` sets the version used everywhere else.

Without the menu:

```powershell
dot stack node@22 python@3.12      # a release line
dot stack bun@1.2 pnpm@9           # a version: the newest 1.2.x / 9.x, kept there
dot stack node@latest              # back to the default line, newest version
dot stack list                     # what is installed and what you picked
dot stack rm bun                   # uninstall a stack (asks first; -Yes doesn't)
dot stack upgrade                  # update your stacks now (or: dot stack upgrade node pnpm)
dot stack upgrade pnpm latest      # ... and let go of an exact version picked (bun@1.2.23)
dot stack auto install             # daily, in the background (check: only tell me, the default; off)
dot stack-check                    # ids winget dropped, newer release lines to add
```

**Updates.** `dot stack upgrade` takes each app to the newest of its line (Node 22 -> newest 22.x); exact
versions stay unless you add `latest`. Once a day a background check notes what is waiting, and the
greeting says so (`stack: update node 26.15.0, pnpm 12.30.0. Jalankan: dot stack upgrade`). With
`dot stack auto install` it installs them too (log: `%LOCALAPPDATA%\dotfiles\stack-upgrade.log`); Node or
Python installed for all users may then ask for admin. Only stacks you picked are watched.

Unticking a stack in the menu asks whether to uninstall it or just stop updating it. Picks live in
`packages/versions.local` and the manager in `packages/manager.local` (not in git). With winget, Node lines
replace each other (they share one folder); Python, Java, .NET, PHP and Ruby lines install side by side.
`dot doctor` warns when what is installed differs from what you picked (`node: picked 22, installed 26.14.0`).

## Git

Every repo gets sane defaults: `main` as first branch, `pull` rebases, the first `push` sets the upstream,
conflicts show the base. Your own `~/.gitconfig` still wins. Aliases include `git st`, `lg`, `bs` (branches
by date), `undo`, `can`, `gone` and `whoami`; `git aliases` lists them all.

Identities live in `~/.config/git/identities`, not in this repo:

```powershell
dot identity add personal "Budi Santoso" budi@mail.com             # default everywhere
dot identity add kerja "Budi Santoso" budi@kantor.co.id D:\kerja   # every repo under D:\kerja
dot identity use kerja                                             # just this repo
dot identity                                                       # list, and who you are here
```

## Customize

**Theme.** `dot theme <name>` recolours every terminal, VS Code, Hyper and the prompt at once. 29 themes;
`dot theme` lists them in two groups, dark and light, with a colour swatch each.

**Dark base**

| Theme | Feel |
|---|---|
| `mocha` `macchiato` `frappe` | Catppuccin: soft pastels, darkest to lightest |
| `rose-pine` `rose-pine-moon` | Rosé Pine: muted rose and pine, night and dusk |
| `nord` | cool arctic blues |
| `everforest` | warm, low-contrast forest greens |
| `kanagawa` | ink-wash Japanese tones |
| `tokyonight` | deep blue night, gentle neon |
| `onyx` | elegant dark grey and steel with ice blue, and its own prompt symbols (`◈` `⌥` `◇` `∴` `Ψ`) |
| `gruvbox` | retro warm browns and yellows |
| `ristretto` | coffee-dark with warm fruit colours |
| `jade-horse` | soft jade greens |
| `lumon` | calm, all-blue office |
| `ethereal` | navy night with peach text |
| `retro-82` | 80s navy and sunset orange |
| `miasma` | dim olive and amber |
| `last-horizon` | dusky mauve and steel |
| `solitude` | quiet greys |
| `anduril-bluechip` | near-black with electric blue |
| `starship` | graphite with orange |
| `matte-black` | black with amber and red |
| `hackerman` | neon greens on black |
| `vantablack` | pure black, greys only |

**Light base**

| Theme | Feel |
|---|---|
| `latte` | Catppuccin pastels on white |
| `rose-pine-dawn` | Rosé Pine on warm paper |
| `flexoki-light` | ink on cream paper |
| `lupine` | white with blue and violet |
| `white` | pure white, greys only |

Everything after `onyx` in the dark list, plus `flexoki-light`, `lupine` and `white`, comes from
[Omarchy](https://github.com/basecamp/omarchy)’s theme set (`dot theme` marks them). The colours live in [`config/themes.json`](config/themes.json)
only; the choice is per machine. VS Code gets the matching theme extension (Catppuccin for themes that have none).
`dot theme-check` compares the colours with Catppuccin and Omarchy upstream (`-Fix` takes the changes).
The pixel logo keeps its own colours.

**Prompt.** Folder, branch and git changes on the left; language, last command's time and the clock on
the right. Edit with `dot edit prompt` ([`config/starship.toml`](config/starship.toml)).

**Logo.** The default is a little pixel devil with a trident, drawn once per terminal
(`fastfetch/logo.<terminal>.txt`) so it keeps its shape in Windows Terminal, Hyper, VS Code, WezTerm
and Git Bash alike; Neovim's start screen shows it too. `dot logo-style kucing` swaps it for a cat, `dot logo-style synthwave` for a sunset. For your own photo:

```powershell
dot logo ~/Pictures/me.jpg --zoom 1.3 --x 0.6
```

The photo becomes a square (1:1) pixel-art logo as tall as the info beside it. `dot logo` shows it
in every style and asks which one: `natural` (its own colours), `retro` (8 bold colours), `pico8`,
`gameboy`, `theme` (your `dot theme`'s colours), `synthwave` or `grey`. Skip the question with
`--style retro`; `--smooth 1` or `2` for flatter areas, `--fine` for
smaller pixels (quadrant blocks); change it later with `dot logo-redo --style pico8` (or `--style ask`). Terminals
draw rows at different heights, so a version is made for each (Windows Terminal, Hyper, VS Code,
Git Bash's mintty) and the greeting picks the right one. `dot logo-redo` remakes them with the same
photo and options, e.g. after `dot font-size`. Photo logos stay on
your machine (`fastfetch/logo.local.*` is git-ignored).

**Window size.** New windows open centred at 125 x 20 characters on every screen (Windows Terminal,
Git Bash, Hyper, WezTerm, the console); `dot window-size 140x30` changes that on this machine, `dot window-size`
goes back. Only a screen too small for it gets fewer. A window you resize by hand keeps its size:
Hyper gets a small plugin of ours that sizes a window once, when it opens.

**Neovim.** [`config/nvim`](config/nvim) (`dot edit nvim`). It starts with the colours of `dot theme`
(a colour scheme of its own, built from `themes.json`, so all 29 themes work) and follows
`dot theme` while it is open; `:DotTheme` (Space u t) picks one from inside Neovim, for every app.
Plugins come from lazy.nvim the first time it starts, pinned in `lazy-lock.json`; `dot upgrade`
updates them. Leader is Space: press it and wait for the list. `nvim` on its own opens on the
same pixel devil as the greeting, with a menu (`:DotStart` brings it back).

![Neovim](img/nvim.png)

| Keys | |
|---|---|
| `Space Space` / `Space f g` | find a file / text in files |
| `Space f r` / `Space f b` | recent files / open buffers |
| `-` / `Space e` | the folder as a buffer: rename, move, delete by editing lines (oil) |
| `Ctrl+\` | floating terminal, keeps running while hidden |
| `gd`, `K`, `grn`, `gra`, `grr` | definition, hover, rename, code action, references |
| `Space c f` | format |
| `]h` / `[h`, `Space g p`, `Space g b` | next/previous change, preview it, who wrote this line |
| `Space w`, `Ctrl+s` | save |

Language servers: Lua's and a few for config files come along, plus those for the stacks you
picked with `dot stack` (TypeScript for node, Pyright for python, gopls for go, ...); `:Mason`
installs more. With the tree-sitter CLI and a C compiler (`dot stack cpp`) it also builds syntax
trees for more languages.

**WezTerm.** [`config/wezterm`](config/wezterm) (`dot edit wezterm`): the theme, font, font size and
window size of the other terminals, read straight from this repo, so `dot theme` re-colours an
open window at once. Keys follow Windows Terminal: `Ctrl+Shift+T` tab, `Alt+Shift+=` / `Alt+Shift+-`
split, `Alt+arrows` move between panes, `Ctrl+C` copies a selection (else interrupts), `Ctrl+V`
pastes, `Ctrl+Shift+O` opens PowerShell, Git Bash or cmd, `Ctrl+Shift+K` picks a theme. Tabs show
the program's icon and the folder. Your own settings go in `~/.wezterm.local.lua`
(`return function(config) config.font_size = 15 end`).

**Per machine.** `~/.bashrc.local` and `~/.profile.local.ps1` load if they exist and aren't tracked.

## Layout

```text
shell/      bashrc, profile.ps1 (PowerShell), cmd.lua + aliases.doskey + dot-complete.lua (cmd)
config/     themes.json (all colours), starship, Windows Terminal, mintty, VS Code, Hyper, git, vim
  nvim/     Neovim (init.lua, lua/dotfiles/*, colors/dotfiles.lua)
  wezterm/  WezTerm (dotfiles/*.lua)
packages/   core.txt (always), stacks.txt (optional)
tests/      Pester tests (Invoke-Pester tests)
fastfetch/  greeting config, the devil logo (one per terminal) and logo tools
scripts/    what install.ps1 and `dot` run
```

## Notes

- **Speed.** The prompt shows language icons, not versions: a version runs `node --version` and the like
  on every prompt, which can take seconds on Windows. Shell start-up scripts are cached in
  `%LOCALAPPDATA%\dotfiles\cache` and rebuilt on `dot update`.
- **Updates.** Once a day a new terminal checks GitHub in the background; when this repo is behind, the
  greeting says so. `dot update` pulls and applies.
- **Hyper: slow to open, erased letters that stay on screen.** Hyper draws without WebGL and without ligatures
  (`webGLRenderer`, `disableLigatures`). Its ligature add-on opens every installed font at start, which took 14 s
  for 422 fonts on a cold disk. Windows Terminal repaints the whole window on every change
  (`rendering.disablePartialInvalidation`).
- **Moved the folder?** Run `dot apply` from the new place.
- **Uninstall.** `dot uninstall` restores the files from before dotfiles and unhooks cmd, git and the
  environment. Apps, fonts and this folder stay.
- **Tests.** Every push runs [CI](.github/workflows/ci.yml) on Windows: the installer, each shell starting up,
  Clink loading the cmd script, every theme, plus PSScriptAnalyzer and shellcheck. [Pester tests](tests) cover the
  stack helpers, the menus (driven by simulated key presses) and `dot stack` dry runs; a second job really
  installs: a Bun version and back, a Node per folder with mise, pnpm through Corepack. Scripts and `pwsh -Command`
  must print nothing but their own output (no greeting).
- **Kept alive.** CI also runs every Monday, so a winget id, extension or tool that changed upstream shows up
  as a failed run even in a quiet week. [Dependabot](.github/dependabot.yml) sends one pull request a week when the
  GitHub Actions used here have new versions. The [upstream workflow](.github/workflows/upstream.yml) compares the
  themes with their sources every Monday. Changed colours, dropped themes or VS Code theme extensions that
  disappeared fail it, with a report in its summary; new Omarchy themes are a warning.

## Roadmap

Planned work, known gaps and the maintenance routine: [ROADMAP.md](ROADMAP.md).

## License

[MIT](LICENSE). The theme colours come from other MIT projects, listed in
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
