# Shared environment for Reflex Lane scripts. Dot-source it: . "$PSScriptRoot\_env.ps1"
$ErrorActionPreference = 'Stop'

$Script:GodotVersion = '4.7.2'
$Script:GutVersion   = '9.7.0'

$Script:Root    = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$Script:GameDir = Join-Path $Root 'game'
$Script:OutDir  = Join-Path $Root 'out'
$Script:ToolsDir = Join-Path $Root '.tools'

# D-022: the harness never shows a window on the user's screen.
# Tests/lint/diff use --headless. Anything that must really render (screenshots, perf,
# watched scenarios) runs on a separate, invisible Windows desktop via Invoke-Hidden:
# no window, no taskbar entry, no focus stealing.
if (-not ('RLHiddenDesktop' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
public static class RLHiddenDesktop {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateDesktop(string name, IntPtr device, IntPtr devmode, int flags, uint access, IntPtr sa);
    [DllImport("user32.dll", SetLastError = true)] static extern bool CloseDesktop(IntPtr h);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcess(string app, string cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags,
        IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
    [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
    [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr h, out uint code);
    [DllImport("kernel32.dll")] static extern bool TerminateProcess(IntPtr h, uint code);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);

    public static int Run(string desktop, string cmdline, string cwd, uint timeoutMs) {
        IntPtr d = CreateDesktop(desktop, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000u, IntPtr.Zero);
        if (d == IntPtr.Zero) throw new Win32Exception();
        try {
            STARTUPINFO si = new STARTUPINFO();
            si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
            si.lpDesktop = "WinSta0\\" + desktop;
            PROCESS_INFORMATION pi;
            if (!CreateProcess(null, cmdline, IntPtr.Zero, IntPtr.Zero, false, 0x08000000u, IntPtr.Zero, cwd, ref si, out pi))
                throw new Win32Exception();
            uint w = WaitForSingleObject(pi.hProcess, timeoutMs);
            if (w != 0) { TerminateProcess(pi.hProcess, 124); WaitForSingleObject(pi.hProcess, 5000); }
            uint code; GetExitCodeProcess(pi.hProcess, out code);
            CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
            return (int)code;
        } finally { CloseDesktop(d); }
    }
}
'@
}

function ConvertTo-CmdArg([string]$s) {
    if ($s -eq '') { return '""' }
    if ($s -notmatch '[\s"]') { return $s }
    return '"' + ($s -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

# Runs an exe on the invisible desktop; output goes to a log file that is printed afterwards.
function Invoke-Hidden([string]$exe, [string[]]$argList, [int]$TimeoutSec = 300) {
    $log = Join-Path (New-OutDir 'logs') ("hidden-" + [IO.Path]::GetRandomFileName() + ".log")
    $all = @('--log-file', $log) + @($argList)   # before any '--' user args
    $cmd = ((@($exe) + $all) | ForEach-Object { ConvertTo-CmdArg $_ }) -join ' '
    Write-Host ">> [hidden] $([IO.Path]::GetFileName($exe)) $($argList -join ' ')" -ForegroundColor DarkGray
    $code = [RLHiddenDesktop]::Run('ReflexLaneHarness', $cmd, $Root, [uint32]($TimeoutSec * 1000))
    if (Test-Path $log) { Get-Content $log | Out-Host; Remove-Item $log -ErrorAction SilentlyContinue }
    if ($code -eq 124) { Write-Host "TIMEOUT after $TimeoutSec s" -ForegroundColor Red }
    return $code
}

function Get-GodotBin {
    if ($env:GODOT_BIN -and (Test-Path $env:GODOT_BIN)) { return $env:GODOT_BIN }
    $dir = Join-Path $ToolsDir 'godot'
    if (Test-Path $dir) {
        # Prefer the console build: it prints to stdout and returns the exit code.
        $c = Get-ChildItem $dir -Filter "Godot_v$GodotVersion-stable_win64_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($c) { return $c.FullName }
        $g = Get-ChildItem $dir -Filter 'Godot_v*_win64*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($g) { return $g.FullName }
    }
    throw "Godot not found. Run .\scripts\setup.ps1 (with the user's approval) or set GODOT_BIN."
}

function Get-BlenderBin {
    if ($env:BLENDER_BIN -and (Test-Path $env:BLENDER_BIN)) { return $env:BLENDER_BIN }
    $c = Get-ChildItem 'C:\Program Files\Blender Foundation' -Recurse -Depth 2 -Filter 'blender.exe' -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1
    if ($c) { return $c.FullName }
    throw "Blender not found. Set BLENDER_BIN."
}

function New-OutDir([string]$sub) {
    $p = Join-Path $OutDir $sub
    New-Item -ItemType Directory -Force -Path $p | Out-Null
    return $p
}

# Runs a native exe, streams output, returns exit code.
function Invoke-Tool([string]$exe, [string[]]$argList) {
    Write-Host ">> $([IO.Path]::GetFileName($exe)) $($argList -join ' ')" -ForegroundColor DarkGray
    & $exe @argList | Out-Host
    return $LASTEXITCODE
}
