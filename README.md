# dotfiles

Windows terminal setup with one look everywhere: Catppuccin Mocha, JetBrains Mono Nerd Font,
Starship prompt and a fastfetch greeting, across Windows Terminal, Git Bash, PowerShell, CMD and VS Code.

![preview](img/preview.png)

## Install

In PowerShell (no admin needed):

```powershell
irm https://raw.githubusercontent.com/yuxxeun/dotfiles/main/bootstrap.ps1 | iex
```

This installs Git if missing, clones the repo to `~\dotfiles` and runs `install.ps1`.
Restart Windows Terminal when it finishes.

Requires Windows 10/11 with winget.

<details>
<summary>Manual install</summary>

```powershell
git clone https://github.com/yuxxeun/dotfiles $HOME\dotfiles
powershell -ExecutionPolicy Bypass -File $HOME\dotfiles\install.ps1
```

The repo can live anywhere; all configs point to wherever `install.ps1` is run from.
Flags: `-SkipPackages`, `-SkipFont`, `-SkipTerminal`.

</details>

## What it sets up

| | |
|---|---|
| Apps | git, Windows Terminal, PowerShell 7, starship, fastfetch, eza, bat, fzf, zoxide, clink, just, python ([`packages.txt`](packages.txt)) |
| Font | JetBrainsMono Nerd Font, installed per user |
| Shells | bash, PowerShell 5.1 / 7 and CMD (via Clink) share the prompt, aliases and greeting |
| Windows Terminal | Catppuccin Mocha scheme and tab theme, bash as default profile, set as the default terminal app, no startup banners |
| Git Bash window | mintty with the same colours and font |
| Classic console | conhost colours and font, for windows opened outside Windows Terminal (e.g. some "Run as administrator" shortcuts) |
| VS Code | Catppuccin theme and icons, Nerd Font in editor and terminal, indentation defaults; also Cursor, Windsurf and VSCodium if installed |
| Hyper | Nerd Font, colours from `@catppuccin/hyper` |

The font is also installed for all users (one admin prompt), because programs running as Administrator
cannot see per-user fonts.

Existing files are backed up as `*.bak-<timestamp>` before being replaced.
Your own VS Code settings are kept; only the keys in [`editors/vscode.json`](editors/vscode.json) are overwritten.

## Usage

Day-to-day tasks live in the [`justfile`](justfile). Run them from any directory with `dot`:

| Command | |
|---|---|
| `dot` | list all tasks |
| `dot apply` | re-apply configs after editing or moving the repo |
| `dot update` | pull, install any missing apps, re-apply |
| `dot doctor` | check that everything is installed and linked |
| `dot edit <name>` | open a config: `prompt`, `theme`, `info`, `bash`, `pwsh`, `cmd`, `mintty`, `vscode`, `hyper`, `packages` |
| `dot font-size 15` | font size for Windows Terminal and Git Bash |
| `dot font-admin` | install the font for all users (icons in admin terminals) |
| `dot console` | re-apply the classic console theme |
| `dot editors` | re-apply the VS Code / Hyper settings |
| `dot add-app <winget-id> <command>` | install an app and add it to `packages.txt` |
| `dot logo <image>` | use a photo as the greeting logo |
| `dot logo-reset` | back to the default logo |
| `dot logo-style <name>` | pick the default logo: `kucing` (default) or `synthwave` |
| `dot save "message"` / `dot push` | commit / push changes |

Shell aliases: `ll`, `la`, `tree` (eza), `cat` (bat), `z` (zoxide), `Ctrl+R` / `Ctrl+T` (fzf, bash),
`myip`, `weather`, `ff` / `fastfetch`.

### Default logo

Without a photo logo, the greeting shows `fastfetch/logo.txt`: a Catppuccin pixel-art cat (`kucing`),
matching the cat in the prompt. Switch to the retro sunset with `dot logo-style synthwave`, and back with
`dot logo-style kucing`. The designs live in [`fastfetch/gen_logo.py`](fastfetch/gen_logo.py).

### Photo logo

```powershell
dot logo ~/Pictures/me.jpg --zoom 1.3 --x 0.6
```

Turns an image into 28×13 pixel art in Catppuccin greys. Options: `--zoom`, `--x` / `--y` (crop centre, 0–1),
`--cols` / `--rows`, `--tones`, `--colors 12` (keep colour), `--round`.
The result is written to `fastfetch/logo.local.txt`, which is git-ignored, so personal photos stay local.

### Prompt

Language icons appear only in projects that contain a matching file:
Node, Bun, Deno, pnpm, Yarn, Python, Rust, Go, PHP, Java, Kotlin, Dart, .NET, Ruby, Lua and C.
Edit the `format` line in [`starship/starship.toml`](starship/starship.toml) to change the list.

Versions are left out on purpose: showing one runs e.g. `node --version` on every prompt, which takes
0.1–2 s on Windows. To bring one back, add `($version)` after `$symbol` in that module's `format`.

### Speed

The shells cache the output of `starship init`, `zoxide init` and `fzf --bash` in
`%LOCALAPPDATA%\dotfiles\cache`. A cache is rebuilt when the tool's exe is newer than it, and
`dot update` / `dot apply` clear it. In bash, fzf's `**` completion is skipped (it slowed every start);
`Ctrl+R` and `Ctrl+T` still work. PowerShell uses inline history suggestions, which keep typing smooth.

### Machine-specific settings

`~/.bashrc.local` and `~/.profile.local.ps1` are loaded if present and are not tracked.

## Layout

```
bash/         bashrc
cmd/          Clink script and doskey aliases for cmd.exe
editors/      VS Code and Hyper settings
fastfetch/    greeting config, default logo, photo-to-logo converter
mintty/       Git Bash window theme
powershell/   profile for PowerShell 5.1 and 7
scripts/      helpers used by the justfile
starship/     prompt
terminal/     Windows Terminal scheme, theme and defaults
install.ps1   installer
bootstrap.ps1 one-line installer entry point
```

## Moving the repo

Run `dot apply` (or `install.ps1 -SkipPackages -SkipFont`) from the new location.
Until then, shells print a notice instead of failing.

## Uninstall

Restore the `*.bak-*` copies of `~/.bashrc`, `~/.bash_profile`, `~/.minttyrc`, the PowerShell profiles,
the Windows Terminal and VS Code `settings.json`, then run `clink autorun uninstall`.
