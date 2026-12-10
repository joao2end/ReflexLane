# Opens the game in a window. Extra args after -- go to the game (user args).
param([string]$Scene = '', [switch]$Editor, [Parameter(ValueFromRemainingArguments = $true)][string[]]$GameArgs)
. "$PSScriptRoot\_env.ps1"
$godot = Get-GodotBin
$a = @('--path', $GameDir)
if ($Editor) { $a += '--editor' }
if ($Scene) { $a += $Scene }
if ($GameArgs) { $a += '--'; $a += $GameArgs }
exit (Invoke-Tool $godot $a)
