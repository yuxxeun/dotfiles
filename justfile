# dotfiles tasks. Run `dot` (from anywhere) or `just` (in this folder) to list them,
# e.g.  dot logo ~/Pictures/me.jpg --zoom 1.3
set quiet := true
set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command"]

dot := justfile_directory()
ff  := dot / "fastfetch"

# list all recipes
default:
    just --justfile '{{justfile()}}' --list --unsorted

# ── Setup ─────────────────────────────────────────────────────

# full install: apps, font, shells, Windows Terminal + Git Bash theme
install:
    & '{{dot}}\install.ps1'

# re-apply configs & theme (after editing, or after moving this folder)
apply:
    & '{{dot}}\install.ps1' -SkipPackages -SkipFont

# pull the latest dotfiles from GitHub, install any missing apps, re-apply
update:
    git -C '{{dot}}' pull --ff-only
    & '{{dot}}\install.ps1'

# update the managed apps (base + your stacks) with winget, and Neovim's plugins
upgrade:
    & '{{dot}}\scripts\upgrade.ps1'
    if (Get-Command nvim -ErrorAction SilentlyContinue) { Write-Host '  Neovim plugins' -ForegroundColor DarkGray; nvim --headless '+Lazy! update' +qa 2>&1 | Out-Null }

# free disk space: npm/pnpm/bun/pip/uv/go caches, old temp files, Recycle Bin (asks first)
clean:
    & '{{dot}}\scripts\clean.ps1'

# undo the install: shells, terminal, editors, git back to how they were (asks first)
uninstall:
    & '{{dot}}\scripts\uninstall.ps1'

# check that everything is installed and wired up
doctor:
    & '{{dot}}\scripts\doctor.ps1'

# Python image library needed by the logo tools
deps:
    python -m pip install --user --upgrade pillow

# ── Logo ──────────────────────────────────────────────────────

# photo -> square pixel-art logo: shows every style (natural retro pico8 gameboy theme synthwave grey) and asks. Options: --style retro --smooth 2 --fine --zoom 1.3 --x 0.7 --y 0.4 --round
logo image *args:
    Set-Location '{{invocation_directory_native()}}'; python '{{ff}}\photo2logo.py' '{{replace(image, "'", "''")}}' {{args}}
    & '{{dot}}\scripts\show.ps1'

# same, in the theme's grey tones (--tones 6 for fewer)
logo-grey image *args:
    Set-Location '{{invocation_directory_native()}}'; python '{{ff}}\photo2logo.py' '{{replace(image, "'", "''")}}' --style grey {{args}}
    & '{{dot}}\scripts\show.ps1'

# remake the photo logo with the same photo and options; add e.g. --style pico8 or --style ask to change the style
logo-redo *args:
    python '{{ff}}\photo2logo.py' --redo {{args}}
    & '{{dot}}\scripts\show.ps1'

# back to the default logo (drops the photo logo)
logo-reset:
    Remove-Item '{{ff}}\logo.local.*' -ErrorAction SilentlyContinue; 'Logo kembali ke logo bawaan.'
    & '{{dot}}\scripts\show.ps1'

# pick the default logo (shown when there is no photo logo): iblis | kucing | synthwave
logo-style style="iblis":
    python '{{ff}}\gen_logo.py' --style {{style}}
    & '{{dot}}\scripts\show.ps1'

# show the logo + system info
show:
    & '{{dot}}\scripts\show.ps1'

# ── Look & feel ───────────────────────────────────────────────

# colour theme on this machine: one of the 29 in config/themes.json (no name lists them)
theme name="":
    & '{{dot}}\scripts\theme.ps1' '{{name}}'
    if ('{{name}}') { & '{{dot}}\install.ps1' -SkipPackages -SkipFont }

# compare the themes with Catppuccin and Omarchy upstream (-Fix takes changed colours)
theme-check *args:
    & '{{dot}}\scripts\theme-upstream.ps1' {{args}}

# font size on this machine, in points: auto (fits the screen) or e.g. 15. Terminal, Git Bash, Hyper, console
font-size size="auto":
    & '{{dot}}\scripts\font-size.ps1' {{size}}
    & '{{dot}}\install.ps1' -SkipPackages -SkipFont

# size a new window opens at, in characters, the same on every screen: auto (125x20) or e.g. 140x30
window-size size="auto":
    & '{{dot}}\scripts\font-size.ps1' -Window '{{size}}'
    & '{{dot}}\install.ps1' -SkipPackages -SkipFont

# install the font for all users, so terminals run as Administrator show icons (asks for admin)
font-admin:
    Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File "{{dot}}\scripts\font-system.ps1" -Source "{{env_var('LOCALAPPDATA')}}\Microsoft\Windows\Fonts"'

# theme + Nerd Font for the classic console window (admin shortcuts, old apps)
console:
    & '{{dot}}\scripts\console.ps1'

# theme + Nerd Font for VS Code (theme, icons, font, indent) and Hyper
editors:
    & '{{dot}}\scripts\editors.ps1'

# open a config: prompt | theme | info | bash | pwsh | cmd | alias-cmd | mintty | vim | nvim | wezterm | vscode | hyper | packages | stacks | git | justfile
edit what="prompt":
    & '{{dot}}\scripts\edit.ps1' {{what}}

# ── Apps ──────────────────────────────────────────────────────

# language stacks: no name opens a menu; or  node@22 bun, any winget app (elixir postgresql@16) | list | upgrade [pnpm] [latest] | rm <stack> | auto | manager
stack *names:
    & '{{dot}}\scripts\packages.ps1' {{names}}

# check packages/stacks.txt against winget: ids that are gone, newer release lines
stack-check:
    & '{{dot}}\scripts\stacks-check.ps1'

# install an app and remember it, e.g.  dot add-app BurntSushi.ripgrep.MSVC rg
add-app id cmd:
    winget install --id {{id}} -e --accept-source-agreements --accept-package-agreements
    Add-Content '{{dot}}\packages\core.txt' ('{0,-27} {1}' -f '{{id}}', '{{cmd}}')

# list the base apps the installer manages
apps:
    Get-Content '{{dot}}\packages\core.txt' | Where-Object { $_ -and -not $_.StartsWith('#') }

# ── Git ───────────────────────────────────────────────────────

# git name/email: list | add <id> "<Full Name>" <email> [folder] | use <id> | rm <id>
identity action="list" id="" fullname="" email="" folder="":
    & '{{dot}}\scripts\identity.ps1' '{{action}}' '{{id}}' '{{replace(fullname, "'", "''")}}' '{{email}}' '{{folder}}' -Cwd '{{invocation_directory_native()}}'

# delete local branches that are merged or gone on the remote (asks first)
git-clean:
    & '{{dot}}\scripts\git-clean.ps1' '{{invocation_directory_native()}}'
# ── This repo ─────────────────────────────────────────────────

# show what changed
status:
    git -C '{{dot}}' status --short

# commit everything, e.g.  just save "ganti warna prompt"
save msg="update dotfiles":
    git -C '{{dot}}' add -A
    git -C '{{dot}}' commit -m '{{replace(replace(msg, "'", "''"), '"', '\"')}}'

# push to GitHub
push:
    git -C '{{dot}}' push
