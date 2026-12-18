param(
  [string]$Exe = '.\TyReader.exe',
  [string[]]$AppArgs = @()
)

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

$proc = Start-Process -FilePath $Exe -ArgumentList $AppArgs -PassThru
Start-Sleep -Seconds 3

if ($proc.HasExited) {
  Write-Host "Process exited early with code $($proc.ExitCode)"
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
  exit 1
}

[void]$proc.CloseMainWindow()
if (-not $proc.WaitForExit(5000)) {
  Write-Host 'Did not exit within 5 seconds; killing by PID'
  Stop-Process -Id $proc.Id -Force
}
Write-Host 'OK'
exit 0
