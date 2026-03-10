Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class CursorHelper {
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; }
    [DllImport("user32.dll")]
    public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")]
    public static extern int GetSystemMetrics(int nIndex);
}
"@

$sm = [CursorHelper]::GetSystemMetrics(94)
$mt = [CursorHelper]::GetSystemMetrics(95)
Write-Host "SM_DIGITIZER=$sm SM_MAXIMUMTOUCHES=$mt"
Write-Host "Monitoring cursor for 30s - TOUCH THE SCREEN NOW"

$lastX = -1; $lastY = -1; $moves = 0
for ($i = 0; $i -lt 60; $i++) {
    $p = New-Object CursorHelper+POINT
    [CursorHelper]::GetCursorPos([ref]$p) | Out-Null
    if ($p.X -ne $lastX -or $p.Y -ne $lastY) {
        Write-Host ("{0:HH:mm:ss.fff} MOVED X={1} Y={2}" -f (Get-Date), $p.X, $p.Y)
        $lastX = $p.X; $lastY = $p.Y; $moves++
    }
    Start-Sleep -Milliseconds 500
}
Write-Host "Total cursor moves detected: $moves"
