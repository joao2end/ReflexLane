# Installs the exported build to a stable place and (re)creates the shortcuts.
#   .\scripts\install.ps1
# Copies out/export/ReflexLane.exe to %LOCALAPPDATA%\ReflexLane\ReflexLane.exe and creates
# "Reflex Lane" shortcuts in the Start Menu and on the Desktop pointing there. A taskbar pin
# made from those shortcuts keeps working: the path never changes, only the exe is replaced.
# Called automatically at the end of export.ps1.
. "$PSScriptRoot\_env.ps1"

$src = Join-Path $OutDir 'export\ReflexLane.exe'
if (-not (Test-Path $src)) { Write-Host "No build at $src; run .\scripts\export.ps1 first." -ForegroundColor Red; exit 1 }

$installDir = Join-Path $env:LOCALAPPDATA 'ReflexLane'
New-Item -ItemType Directory -Force -Path $installDir | Out-Null
$dest = Join-Path $installDir 'ReflexLane.exe'

$running = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $dest }
if ($running) {
    Write-Host 'Installed Reflex Lane is running; close it and run .\scripts\install.ps1 again to update.' -ForegroundColor Yellow
    exit 2
}
Copy-Item $src $dest -Force

$shell = New-Object -ComObject WScript.Shell
$targets = @(
    (Join-Path ([Environment]::GetFolderPath('Programs')) 'Reflex Lane.lnk'),
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Reflex Lane.lnk')
)
foreach ($lnkPath in $targets) {
    $lnk = $shell.CreateShortcut($lnkPath)
    $lnk.TargetPath = $dest
    $lnk.WorkingDirectory = $installDir
    $lnk.IconLocation = "$dest,0"
    $lnk.Description = 'Reflex Lane - treino de mecanicas de MOBA'
    $lnk.Save()
}
$built = (Get-Item $dest).LastWriteTime.ToString('yyyy-MM-dd HH:mm')
Write-Host "INSTALL OK: $dest (build $built)" -ForegroundColor Green
Write-Host "Shortcuts: $($targets -join ' ; ')"
exit 0
