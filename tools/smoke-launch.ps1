param(
  [string]$Exe = '.\TyReader.exe',
  [string[]]$AppArgs = @()
)

# Starts TyReader, checks that its main window (and no dialog) is up after 3 seconds,
# closes it and checks that it exits by itself. Unless -AppArgs holds a --data-dir=,
# the program runs on a fresh temporary data directory, so a smoke launch never touches
# the user's settings or library; that directory is removed afterwards.

if (-not (Test-Path -LiteralPath $Exe -PathType Leaf)) {
  Write-Host "FAIL: no program at $Exe (build it with: lazbuild TyReader.lpi)"
  exit 2
}

$TempDataDir = $null
if (-not ($AppArgs | Where-Object { $_ -like '--data-dir=*' })) {
  $TempDataDir = Join-Path ([IO.Path]::GetTempPath()) ('tyreader-smoke-' + [Guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $TempDataDir | Out-Null
  $AppArgs = @("--data-dir=$TempDataDir") + $AppArgs
  Write-Host "Data directory: $TempDataDir (fresh, temporary; removed afterwards)"
}
else {
  Write-Host "Data directory: as passed ($(@($AppArgs | Where-Object { $_ -like '--data-dir=*' })[0]))"
}

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public static class SmokeWin
{
  private delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);

  [DllImport("user32.dll")] private static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);

  public static List<string[]> VisibleWindows(uint targetPid)
  {
    var result = new List<string[]>();
    EnumProc cb = delegate(IntPtr h, IntPtr l)
    {
      uint pid;
      GetWindowThreadProcessId(h, out pid);
      if (pid == targetPid && IsWindowVisible(h))
      {
        var cls = new StringBuilder(256);
        var txt = new StringBuilder(512);
        GetClassName(h, cls, cls.Capacity);
        GetWindowText(h, txt, txt.Capacity);
        result.Add(new string[] { cls.ToString(), txt.ToString() });
      }
      return true;
    };
    EnumWindows(cb, IntPtr.Zero);
    GC.KeepAlive(cb);
    return result;
  }
}
'@

function Remove-TempDataDir {
  if ($TempDataDir -and (Test-Path -LiteralPath $TempDataDir)) {
    Remove-Item -LiteralPath $TempDataDir -Recurse -Force
  }
}

# Windows PowerShell 5.1 refuses an empty -ArgumentList and does not quote arguments
$Quoted = @($AppArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
if ($Quoted.Count -gt 0) {
  $proc = Start-Process -FilePath $Exe -ArgumentList $Quoted -PassThru
}
else {
  $proc = Start-Process -FilePath $Exe -PassThru
}
# Windows PowerShell 5.1 only fills ExitCode if the process handle was read while it ran
$null = $proc.Handle
Start-Sleep -Seconds 3

if ($proc.HasExited) {
  Write-Host "FAIL: the process exited early with code $($proc.ExitCode)"
  Remove-TempDataDir
  exit 1
}

$windows = [SmokeWin]::VisibleWindows([uint32]$proc.Id)
Write-Host "Visible top-level windows of PID $($proc.Id):"
foreach ($w in $windows) { Write-Host ("  class='{0}' title='{1}'" -f $w[0], $w[1]) }

$hasDialog = @($windows | Where-Object { $_[0] -eq '#32770' }).Count -gt 0
$hasMain = @($windows | Where-Object { $_[1] -like '*TyReader*' }).Count -gt 0

if ($hasDialog -or -not $hasMain) {
  if ($hasDialog) { Write-Host 'FAIL: a dialog window (#32770) is open' }
  else { Write-Host 'FAIL: no window with TyReader in its title' }
  if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force }
  Remove-TempDataDir
  exit 1
}

[void]$proc.CloseMainWindow()
if (-not $proc.WaitForExit(5000)) {
  Write-Host 'FAIL: did not exit within 5 seconds of being closed; killed by PID'
  Stop-Process -Id $proc.Id -Force
  Remove-TempDataDir
  exit 1
}
$code = $proc.ExitCode
Remove-TempDataDir
if ($code -ne 0) {
  Write-Host "FAIL: exited with code $code"
  exit 1
}
Write-Host "OK (exit code $code)"
exit 0
