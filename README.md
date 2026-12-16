# dotfiles

[![CI](https://github.com/yuxxeun/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/yuxxeun/dotfiles/actions/workflows/ci.yml)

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

- **Apps** from [`packages/core.txt`](packages/core.txt): starship, fastfetch, eza, bat, fzf, zoxide, clink, just, and more
- **Font** for your user and for all users, so admin windows show icons too
- **One prompt** in bash, PowerShell 5.1/7 and cmd, with the same aliases and greeting
- **One theme** in Windows Terminal, the Git Bash window, the classic console, VS Code and Hyper, from one palette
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
| `dot theme nord` | switch the colour theme: 28 to pick from, dark and light (`dot theme` shows them) |
| `dot upgrade` | update the managed apps with winget |
| `dot clean` | free disk space: package caches, old temp files, Recycle Bin (asks first) |
| `dot edit prompt` | open a config: `prompt`, `theme`, `info`, `bash`, `pwsh`, `cmd`, ... |
| `dot font-size 15` | font size on this machine (`auto` fits the screen, the default) |
| `dot logo <image>` | turn a photo into the greeting logo |
| `dot logo-reset` | back to the default logo |
| `dot stack` | pick language stacks and their versions in a menu (`dot stack node@22 bun` without one) |
| `dot identity` | git name/email, see below |
| `dot git-clean` | delete merged or gone branches in the current repo |
| `dot add-app <id> <cmd>` | install an app with winget and keep it in the list |
| `dot uninstall` | put everything back the way it was (asks first) |

Aliases: `ls` `ll` `la` `tree` (eza), `cat` (bat), `z` (zoxide), `Ctrl+R` `Ctrl+T` `Alt+C` (fzf, in cmd too), `g` (git), `lg` (lazygit), `ff`, `myip`, `weather`.

## Stacks

`node` (+ pnpm) · `bun` · `deno` · `python` (+ uv) · `go` · `rust` · `cpp` · `java` · `dotnet` · `php` · `ruby` · `zig` ·
`tools` (gh, ripgrep, fd, jq, lazygit, delta) · `docker`. What you pick is remembered on this machine and
`dot update` keeps it installed. Edit the list with `dot edit stacks`.

**Versions.** `dot stack` opens a menu: tick the stacks with the arrow keys and Space, then choose
*pick a line / version* to say which Node, Python, Bun, pnpm, ... you want. Two steps per app:

- **Release line**: Node `LTS` `24` `22` `20` `current`, Python `3.14`…`3.11`, Java `25` `21` `17` `11`,
  .NET `10` `9` `8`, PHP `8.5`…`8.3`, Ruby `3.4` `4.0` `3.3`. `dot upgrade` keeps it up to date within that line.
- **Version**: *newest* (follows updates), or an exact one such as Bun `1.2.23`, which `dot upgrade` leaves alone.

Without the menu:

```powershell
dot stack node@22 python@3.12      # a release line
dot stack bun@1.2 pnpm@9           # a version: the newest 1.2.x / 9.x, kept there
dot stack node@latest              # back to the default line, newest version
dot stack list                     # what is installed and what you picked
```

Picks live in `packages/versions.local` (not in git). Node lines replace each other (they share one
folder); Python, Java, .NET, PHP and Ruby lines install side by side.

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

**Theme.** `dot theme <name>` recolours every terminal, VS Code, Hyper and the prompt at once. 28 themes;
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

Everything after `tokyonight` in the dark list, plus `flexoki-light`, `lupine` and `white`, comes from
[Omarchy](https://github.com/basecamp/omarchy)’s theme set (`dot theme` marks them). The colours live in [`config/themes.json`](config/themes.json)
only; the choice is per machine. VS Code gets the matching theme extension (Catppuccin for themes that have none).
The pixel-cat logo keeps its own colours.

**Prompt.** Folder, branch and git changes on the left; language, last command's time and the clock on
the right. Edit with `dot edit prompt` ([`config/starship.toml`](config/starship.toml)).

**Logo.** The default is a pixel cat. `dot logo-style synthwave` swaps it for a sunset. For your own photo:

```powershell
dot logo ~/Pictures/me.jpg --zoom 1.3 --x 0.6
```

Photo logos stay on your machine (`fastfetch/logo.local.txt` is git-ignored).

**Per machine.** `~/.bashrc.local` and `~/.profile.local.ps1` load if they exist and aren't tracked.

## Layout

```text
shell/      bashrc, profile.ps1 (PowerShell), cmd.lua + aliases.doskey (cmd)
config/     themes.json (all colours), starship, Windows Terminal, mintty, VS Code, Hyper, git, vim
packages/   core.txt (always), stacks.txt (optional)
fastfetch/  greeting config, logo and logo tools
scripts/    what install.ps1 and `dot` run
```

## Notes

- **Speed.** The prompt shows language icons, not versions: a version runs `node --version` and the like
  on every prompt, which can take seconds on Windows. Shell start-up scripts are cached in
  `%LOCALAPPDATA%\dotfiles\cache` and rebuilt on `dot update`.
- **Updates.** Once a day a new terminal checks GitHub in the background; when this repo is behind, the
  greeting says so. `dot update` pulls and applies.
- **Moved the folder?** Run `dot apply` from the new place.
- **Uninstall.** `dot uninstall` restores the files from before dotfiles and unhooks cmd, git and the
  environment. Apps, fonts and this folder stay.
- **Tests.** Every push runs [CI](.github/workflows/ci.yml) on Windows: the installer, each shell starting up,
  Clink loading the cmd script, every theme, plus PSScriptAnalyzer and shellcheck.
