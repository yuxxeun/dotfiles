# dotfiles

Terminal Windows yang terasa seperti Linux/macOS, dipasang dengan **satu perintah**.

- 🎨 Tema **Catppuccin Mocha** (calm, gelap, pastel) di Windows Terminal
- 🔤 Font **JetBrainsMono Nerd Font** (dengan ikon)
- ❯ Prompt **Starship** yang sama di **bash, PowerShell 5/7, dan CMD**
- 🌅 Logo synthwave + info sistem (**fastfetch**) setiap buka terminal
- 🧰 `curl`, `ssh`, `git`, `eza` (ls), `bat` (cat), `fzf`, `zoxide`
- 🚫 Tanpa banner "Microsoft Windows [Version…]" / "Copyright…"

---

## 🚀 Pasang di mesin baru

Buka **PowerShell** (tidak perlu Administrator), lalu jalankan:

```powershell
irm https://raw.githubusercontent.com/yuxxeun/dotfiles/main/bootstrap.ps1 | iex
```

Selesai. **Tutup lalu buka lagi Windows Terminal.**

Perintah itu akan:

1. Memasang Git kalau belum ada
2. Clone repo ini ke `C:\Users\<kamu>\dotfiles`
3. Menjalankan `install.ps1`, yang memasang semua yang ada di bawah

> Butuh: Windows 10/11 dengan **winget** (bawaan Windows 11; di Windows 10 pasang/update
> "App Installer" dari Microsoft Store) dan koneksi internet. Total unduhan ±200 MB.

### Cara manual (kalau tidak mau pakai `irm | iex`)

```powershell
winget install -e --id Git.Git
```
```powershell
git clone https://github.com/yuxxeun/dotfiles $HOME\dotfiles
```
```powershell
powershell -ExecutionPolicy Bypass -File $HOME\dotfiles\install.ps1
```

Mau pakai folder lain? Clone ke mana saja (misal `D:\dotfiles`), lalu jalankan `install.ps1` dari sana.
Semua config otomatis menunjuk ke folder tempat repo berada.

---

## ⚙️ Apa yang dilakukan `install.ps1`

| Langkah | Detail |
|---|---|
| Paket | Pasang isi `packages.txt` lewat winget (yang sudah ada dilewati) |
| Font | JetBrainsMono Nerd Font untuk user ini, tanpa admin |
| Bash | `~/.bashrc` → memuat `bash/bashrc` dari repo |
| PowerShell | Profil 5.1 & 7 → memuat `powershell/profile.ps1`; execution policy user diset `RemoteSigned` agar profil bisa jalan |
| CMD | Clink + `cmd/dotfiles.lua` (prompt, alias, logo) |
| Jendela Git Bash (mintty) | `~/.minttyrc` dari `mintty/minttyrc`: tema Catppuccin + Nerd Font |
| Terminal default | Windows Terminal jadi terminal default Windows, jadi CMD/PowerShell dari Start ikut bertema |
| Env | `DOTFILES` dan `STARSHIP_CONFIG` di environment user |
| Windows Terminal | Tema Catppuccin Mocha, font, padding, tanpa banner, profil **bash** jadi default. Bisa juga untuk Terminal yang belum pernah dibuka |

- Aman dijalankan berulang kali.
- File yang diganti di-backup dulu (`*.bak-<tanggal>`), termasuk `settings.json` Windows Terminal.
- Lewati bagian tertentu dengan `-SkipPackages`, `-SkipFont`, atau `-SkipTerminal`.

---

## 📁 Struktur

```
dotfiles/
├─ bootstrap.ps1            # perintah satu baris untuk mesin baru
├─ install.ps1              # installer utama
├─ packages.txt             # daftar aplikasi (winget)
├─ bash/bashrc              # Git Bash: alias, prompt, logo
├─ powershell/profile.ps1   # PowerShell 5.1 & 7
├─ cmd/dotfiles.lua         # CMD lewat Clink
├─ cmd/aliases.doskey       # alias CMD
├─ mintty/minttyrc          # jendela Git Bash (tema + font)
├─ starship/starship.toml   # prompt (kapsul path, git, bahasa)
├─ fastfetch/config.jsonc   # info sistem
├─ fastfetch/logo.txt       # logo synthwave (hasil gen_logo.py)
├─ fastfetch/gen_logo.py    # generator logo synthwave
├─ fastfetch/photo2logo.py  # foto -> logo (hasil: logo.local.txt, tidak di-commit)
└─ terminal/settings.json   # warna, font, jarak Windows Terminal
```

`~/.bashrc` dan `$PROFILE` hanya berisi 2–3 baris yang menunjuk ke repo ini.
Jadi semua perubahan cukup dilakukan di repo.

---

## ✏️ Mengubah & update

| Mau ubah | Edit | Berlaku |
|---|---|---|
| Prompt | `starship/starship.toml` | tab baru |
| Alias bash / PowerShell / CMD | `bash/bashrc`, `powershell/profile.ps1`, `cmd/aliases.doskey` | tab baru (atau `reload` di bash) |
| Info sistem | `fastfetch/config.jsonc` | tab baru |
| Logo | `fastfetch/gen_logo.py`, lalu `python fastfetch/gen_logo.py` | tab baru |
| Warna / font / jarak Terminal | `terminal/settings.json` | jalankan ulang `install.ps1 -SkipPackages -SkipFont` |
| Tambah aplikasi | `packages.txt` | jalankan ulang `install.ps1` |

### 🖼️ Logo dari foto sendiri

```powershell
python $HOME\dotfiles\fastfetch\photo2logo.py C:\path\ke\foto.jpg
```

Hasilnya `fastfetch/logo.local.txt`: block-art berwarna dengan potongan bulat seperti avatar.
File ini **tidak ikut ke git** (ada di `.gitignore`), jadi foto pribadi tidak ter-upload ke GitHub.
Kalau file ini ada, semua shell memakainya. Hapus file itu untuk kembali ke logo synthwave.

Opsi:

| Opsi | Fungsi |
|---|---|
| `--zoom 1.4` | potong lebih dekat ke wajah |
| `--x 0.4 --y 0.3` | geser titik tengah potongan (0–1) |
| `--square` | potongan kotak, bukan bulat |
| `--gray` | hitam-putih |
| `--pixel` | gaya pixel-art: 5 warna + dithering retro |
| `--palette mocha\|mono\|lavender` | palet untuk `--pixel` (abu Catppuccin / hitam-putih / lavender) |
| `--dither 0.4` | kekuatan dithering, `0` = rata tanpa pola |
| `--chunky` | piksel ekstra besar (resolusi setengah) |

Contoh yang terpasang sekarang:

```powershell
python $HOME\dotfiles\fastfetch\photo2logo.py $HOME\Pictures\noFilter.jpg --square --pixel --palette mocha --dither 0.4 --x 0.75
```

Butuh Python + Pillow: `pip install pillow`.

### 🧩 Info bahasa di prompt

Muncul **otomatis** hanya kalau folder punya file penandanya:

| Muncul | Kalau ada file |
|---|---|
| Node | `package.json` |
| Bun | `bun.lock` |
| Deno | `deno.json` |
| pnpm | `pnpm-lock.yaml` |
| Yarn | `yarn.lock` |
| Python | `pyproject.toml`, `requirements.txt` |
| Rust | `Cargo.toml` |
| Go | `go.mod` |
| PHP | `composer.json` atau `*.php` |

Juga tersedia: Java, Kotlin, Dart, .NET, Ruby, Lua, dan C.
Tambah atau hapus di baris `format` pada `starship/starship.toml`.

Di mesin lain, ambil perubahan terbaru dengan `dotup` (bash / PowerShell / CMD).
Itu sama dengan `git pull` di folder dotfiles.

Setting khusus satu mesin (tidak ikut git): `~/.bashrc.local` dan `~/.profile.local.ps1`.

---

## ⌨️ Perintah berguna

| Perintah | Fungsi |
|---|---|
| `ll` / `la` / `tree` | daftar file dengan ikon & status git |
| `z <nama>` | lompat ke folder yang sering dibuka |
| `Ctrl+R` / `Ctrl+T` | cari riwayat perintah / cari file (bash) |
| `cat file` | tampilkan file dengan warna sintaks |
| `myip`, `weather` | IP publik, cuaca |
| `fastfetch` (bash) / `ff` (PowerShell) | tampilkan logo + info lagi |
| `dotup` | update dotfiles dari GitHub |

---

## 🚚 Pindah folder / partisi

Lokasi repo tercatat di 4 tempat:

- `~/.bashrc`
- profil PowerShell
- env `DOTFILES` dan `STARSHIP_CONFIG`
- skrip Clink untuk CMD

Setelah memindahkan folder (misal ke `D:\dotfiles`), jalankan sekali dari lokasi baru:

```powershell
powershell -ExecutionPolicy Bypass -File D:\dotfiles\install.ps1 -SkipPackages -SkipFont
```

Kalau lupa, shell tidak rusak, tapi menampilkan pesan
"dotfiles tidak ditemukan di … jalankan install.ps1 dari lokasi barunya".

---

## 🙈 Yang tidak ikut ke git (`.gitignore`)

| Pola | Isi |
|---|---|
| `fastfetch/logo.local.txt`, `*.local`, `*.local.*` | Logo dari foto pribadi & setting khusus mesin |
| `*.bak-*` | Backup yang dibuat installer |
| `__pycache__/`, `*.pyc`, `.venv/` | Sisa Python |
| `.vscode/`, `.idea/`, `*.swp`, `Thumbs.db`, `desktop.ini`, `.DS_Store` | File editor & OS |

Aturan baris file ada di `.gitattributes`:

- Semua file memakai LF, karena bash error kalau ketemu CRLF.
- Kecuali `.ps1`, `.bat`, dan `.cmd`, yang memakai CRLF.
- Gambar dan font ditandai biner.

---

## ↩️ Mengembalikan

Kembalikan file `*.bak-<tanggal>` yang dibuat installer:

- `~/.bashrc`
- `~/.bash_profile`
- `Documents\PowerShell\…profile.ps1`
- `settings.json` Windows Terminal

Untuk CMD, jalankan `clink autorun uninstall`.
