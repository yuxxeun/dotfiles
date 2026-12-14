# dotfiles

My Windows terminal setup. Catppuccin Mocha, JetBrains Mono Nerd Font, a Starship prompt and a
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

The folder can be anywhere. Flags: `-SkipPackages`, `-SkipFont`, `-SkipTerminal`.

</details>

## What you get

- **Apps** from [`packages.txt`](packages.txt): starship, fastfetch, eza, bat, fzf, zoxide, clink, just, and more
- **Font** for your user and for all users, so admin windows show icons too
- **One prompt** in bash, PowerShell 5.1/7 and cmd, with the same aliases and greeting
- **One theme** in Windows Terminal, the Git Bash window, the classic console, VS Code and Hyper

Files it replaces are backed up as `*.bak-<timestamp>`. Your VS Code settings are kept, apart from the
keys in [`editors/vscode.json`](editors/vscode.json).

## Commands

Run `dot` from any folder to see every task. The ones you'll use:

| Command | Does |
|---|---|
| `dot update` | pull the latest version and apply it |
| `dot apply` | apply your edits (or after moving the folder) |
| `dot doctor` | check that everything is in place |
| `dot edit prompt` | open a config: `prompt`, `theme`, `info`, `bash`, `pwsh`, `cmd`, ... |
| `dot font-size 15` | change the font size |
| `dot logo <image>` | turn a photo into the greeting logo |
| `dot logo-reset` | back to the default logo |
| `dot add-app <id> <cmd>` | install an app with winget and keep it in the list |

Aliases: `ls` `ll` `la` `tree` (eza), `cat` (bat), `z` (zoxide), `Ctrl+R` `Ctrl+T` (fzf), `ff`, `myip`, `weather`.

## Customize

**Prompt.** Folder, branch and git changes on the left; language, last command's time and the clock on
the right. Edit with `dot edit prompt` ([`starship/starship.toml`](starship/starship.toml)).

**Logo.** The default is a pixel cat. `dot logo-style synthwave` swaps it for a sunset. For your own photo:

```powershell
dot logo ~/Pictures/me.jpg --zoom 1.3 --x 0.6
```

Photo logos stay on your machine (`fastfetch/logo.local.txt` is git-ignored).

**Per machine.** `~/.bashrc.local` and `~/.profile.local.ps1` load if they exist and aren't tracked.

## Notes

- **Speed.** The prompt shows language icons, not versions: a version runs `node --version` and the like
  on every prompt, which can take seconds on Windows. Shell start-up scripts are cached in
  `%LOCALAPPDATA%\dotfiles\cache` and rebuilt on `dot update`.
- **Moved the folder?** Run `dot apply` from the new place.
- **Uninstall.** Restore the `*.bak-*` files (`~/.bashrc`, `~/.minttyrc`, PowerShell profiles, Windows
  Terminal and VS Code `settings.json`) and run `clink autorun uninstall`.
