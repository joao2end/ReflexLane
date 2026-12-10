# Runs GUT tests headless. Exit code 0 = all pass.
param([string]$Filter = '', [string]$Dir = 'res://tests/')
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$out = New-OutDir 'tests'

# Make sure resources/class_names are imported (needed after new files or assets).
Invoke-Tool $godot @('--headless', '--path', $GameDir, '--import') | Out-Null

$a = @('--headless', '--fixed-fps', '60', '--path', $GameDir, '-s', 'res://addons/gut/gut_cmdln.gd',
       "-gdir=$Dir", '-ginclude_subdirs', '-gexit', "-gjunit_xml_file=$(Join-Path $out 'junit.xml')")
if ($Filter) { $a += "-gselect=$Filter" }
$code = Invoke-Tool $godot $a
if ($code -ne 0) { Write-Host "TESTS FAILED ($code)" -ForegroundColor Red } else { Write-Host 'TESTS OK' -ForegroundColor Green }
exit $code
