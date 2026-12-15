# Catppuccin (current dot theme) + Nerd Font for the classic console window (conhost).
# It is used when something opens outside Windows Terminal, e.g. "Run as administrator"
# on a shortcut, or an old app that starts its own console.
$fit = & "$PSScriptRoot\font-size.ps1" -Fit   # font + window size fitted to this screen
$FontSize = [math]::Round($fit.Pt * 10 / 7)       # cell height in px: 14 pt -> 20 px
function Say($m) { Write-Host "  $m" -ForegroundColor DarkGray }

# Console colour table order: black, blue, green, cyan, red, magenta, yellow, white, then bright.
# Slot 0 is the background (base) and slot 7 the default text, so ScreenColors 0x07 = Catppuccin.
$th = & "$PSScriptRoot\theme.ps1" -Get; $c = $th.P; $a = $th.Ansi
$hex = $c.base, $c.blue, $c.green, $c.teal, $c.red, $c.mauve, $c.yellow, $c.text,
       $a[8], $c.blue, $c.green, $c.teal, $c.red, $c.mauve, $c.yellow, $a[15]
$values = @{
  FaceName     = 'JetBrainsMono NFM'         # Nerd Font Mono: conhost only accepts fixed-pitch fonts
  FontFamily   = 54                          # TrueType, fixed pitch
  FontWeight   = 400
  FontSize     = $FontSize -shl 16
  ScreenColors = 0x07
  PopupColors  = 0x5D                        # magenta box, mauve text
  CursorType   = 1                           # vertical bar
  WindowSize   = ($fit.Rows -shl 16) -bor $fit.Cols          # starting size, rows << 16 | cols
  ScreenBufferSize = (9001 -shl 16) -bor $fit.Cols            # same width, long scrollback
}
for ($i = 0; $i -lt 16; $i++) {
  $c = $hex[$i]
  $values['ColorTable{0:D2}' -f $i] = [Convert]::ToInt32($c.Substring(5, 2) + $c.Substring(3, 2) + $c.Substring(1, 2), 16)   # 0x00BBGGRR
}

# Defaults plus every per-app key (those override the defaults, e.g. PowerShell's blue one).
$keys = @('HKCU:\Console') + (Get-ChildItem 'HKCU:\Console' | Where-Object PSChildName -ne '%%Startup' | ForEach-Object PSPath)
foreach ($k in $keys) {
  foreach ($v in $values.GetEnumerator()) {
    $type = if ($v.Key -eq 'FaceName') { 'String' } else { 'DWord' }
    New-ItemProperty -Path $k -Name $v.Key -Value $v.Value -PropertyType $type -Force | Out-Null
  }
}
Say "console (conhost): $($th.Scheme), font"

# Start menu shortcuts carry their own console colours (PowerShell's blue), which win over the
# registry. Drop that block so they use the settings above.
Add-Type -ErrorAction SilentlyContinue -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
public static class LnkConsole {
  [ComImport, Guid("00021401-0000-0000-C000-000000000046")] class ShellLink {}
  [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("45e2b4ae-b1c3-11d0-b92f-00a0c90312e1")]
  interface IShellLinkDataList {
    void AddDataBlock(IntPtr block); void CopyDataBlock(uint sig, out IntPtr block);
    void RemoveDataBlock(uint sig); void GetFlags(out uint flags); void SetFlags(uint flags);
  }
  public static bool Strip(string path) {
    var link = new ShellLink();
    var file = (IPersistFile)link;
    file.Load(path, 2);
    var data = (IShellLinkDataList)link;
    IntPtr block;
    try { data.CopyDataBlock(0xA0000002, out block); } catch { return false; }   // NT_CONSOLE_PROPS
    if (block == IntPtr.Zero) return false;
    Marshal.FreeHGlobal(block);
    data.RemoveDataBlock(0xA0000002);
    file.Save(path, true);
    return true;
  }
}
'@
$menu = [Environment]::GetFolderPath('Programs')
$links = Get-ChildItem "$menu\Windows PowerShell", "$menu\System Tools", "$menu\Git", "$menu\PowerShell" -Filter *.lnk -ErrorAction SilentlyContinue
$n = 0
foreach ($l in $links) { try { if ([LnkConsole]::Strip($l.FullName)) { $n++ } } catch {} }
if ($n) { Say "$n start menu shortcut(s) now use the theme" }
