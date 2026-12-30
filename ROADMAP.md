# Roadmap

What comes next, and what keeps this repo working once the features are done. Last reviewed: 2026-12-29.

Size: **S** under an hour, **M** an evening, **L** a weekend. Tick a box in the commit that finishes it.

## Now: finish what is half done

- [x] **S** `actions/checkout` 4 → 7.
- [x] **S** *Upstream themes* works on GitHub: on 2026-12-28 it reported that Omarchy dropped Retro '82 (kept here) and has six new themes.
- [ ] **S** Pick from the new Omarchy themes: `afterglow` `omac-os-9` `omac-os-x` `omadore-64` `omarchy-95` `omiga-workbench`.
- [x] **S** `dot stack rm` said "removed" and forgot the app even when winget failed to uninstall it. It now tries twice, and keeps the app on the list if it is still there.
- [x] **S** `yq` stayed after `dot stack rm` on GitHub's runners: their older winget (1.11) answers "not installed" when asked by id, and that was taken for success. It is now removed by its product code.
- [ ] **S** Confirm that erased letters no longer stay on screen in Hyper. Turning WebGL off did not help; since 2026-12-30 ligatures are off too. The glitch was never reproduced: what the shell sends is right, and xterm.js 4.19 on its own draws it right.
- [x] **S** Java 26 and 27 added; 25 (LTS) stays the default.
- [ ] **S** Remove `img/basement.jpeg` and `img/gray.jpg` if they aren't needed: nothing uses them.
- [ ] **S** Tag `v1.0.0` and publish a GitHub release, so there is a known good version to go back to.

## Next: bugs and gaps

- [ ] **M** Test `dot uninstall` for real in CI: install, uninstall, compare with the files from before. It has only ever been tried up to the question it asks, and it is the command people run when something is already wrong.
- [ ] **M** Test `dot update` in CI from the previous release to the current commit. CI only installs on a clean machine; real users upgrade.
- [ ] **M** Pester tests for scripts that change or delete things: `clean`, `identity`, `git-clean`, `uninstall`. Today only the stack helpers, the menus and the settings reader have tests.
- [ ] **S** Stop with a clear message when `dot update` meets local changes or a diverged branch, instead of git's raw error.
- [ ] **S** Start-up time as a number in CI, with a warning when a shell gets much slower. PowerShell 7 takes about 1 s with the profile, 0.4 s without.

## Code smells

- [x] **S** `Say` was defined in 7 scripts; now once, in `scripts/lib.ps1`. `Backup` and `Update-Path` stay double: the two versions do different things.
- [ ] **M** `Show-Menu` in `scripts/lib.ps1` is 106 lines. Split reading keys, filtering and drawing.
- [ ] **M** `install.ps1` does everything in one 330-line file. One function per part (shells, git, Windows Terminal), so each can be tested alone.
- [ ] **M** Choosing the logo is written three times (bash, PowerShell, cmd). Let the installer write the chosen files down once; the shells only read them.
- [ ] **S** Messages mix Indonesian and English. Pick one language.
- [ ] **S** Five empty `catch {}` blocks hide errors. Say why ignoring is fine, or print a warning.
- [x] **S** Comments that still say "Catppuccin theme" where any theme is meant.
- [ ] **S** Fix PSScriptAnalyzer's unused variables and parameters, then let CI fail on those rules. `Write-Host` is fine here.

## Later: features

Only when someone actually misses it. Every feature is also something to maintain.

- [ ] **S** `dot version`: version, commit and date, for bug reports.
- [ ] **M** `CHANGELOG.md`, and `dot update` shows what is new since your last update.
- [ ] **M** `dot backup` / `dot restore`: list the backups the installer makes and put one back.
- [ ] **M** `dot theme auto`: a light theme by day and a dark one at night, following Windows.
- [ ] **S** `dot doctor --fix`: run the suggested fix for each problem it finds.
- [ ] **L** WSL: the same prompt, aliases and theme in Ubuntu.

Not planned: macOS and Linux desktops, more terminals, and more themes just for the count.

## Routine

| When | What | Who |
|---|---|---|
| Every push | Installer, shells, themes and tests | CI |
| Every day | Tell you when this repo has updates | the greeting |
| Every Monday | Full CI, theme sources, GitHub Actions versions | CI, Upstream themes, Dependabot |
| Every month | Merge Dependabot, `dot upgrade`, commit `lazy-lock.json` if Neovim still works, `dot stack-check` | you, 15 minutes |
| Every 3 months | Install on a clean Windows (Windows Sandbox or a VM) with the one-line command from the README | you |
| Every 3 months | Review this file: delete what no longer matters, tag a release | you |
| Every year | Drop what you don't use: aliases, stacks, themes, whole terminals. Check end-of-life versions in `stacks.txt` | you |

GitHub turns scheduled workflows off in a public repo after 60 days without activity. The monthly commit keeps
them on; if they stopped, re-enable them in the Actions tab.

## What keeps a finished project alive

1. **You use it every day.** Annoyances become fixes. A setup its author stopped using is already dead.
2. **Red CI gets fixed first.** Once a failing run is normal, the next real failure goes unnoticed.
3. **Every bug leaves a test behind**, so it can't return quietly.
4. **The outside world is watched.** Finished code still breaks: package ids, extensions and tools change.
5. **Small and regular beats big and rare.** Fifteen minutes a month is easier than a rewrite after a year.
6. **Things get removed.** Less code means less to break and less to remember.
7. **Going back is easy.** Releases, backups and a tested uninstall make changes safe to try.
8. **Reasons are written down.** Comments and commit messages say why, for you in a year.
