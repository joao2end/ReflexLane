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
if (-not ('RLHiddenDesktop2' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
public static class RLHiddenDesktop2 {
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

    // D-123: every harness process (and the processes it starts) runs in a job object that
    // pins it to BELOW_NORMAL priority. Godot raises itself to ABOVE_NORMAL, the same as the
    // visible game, so without this the agents' tests and renders make the game stutter.
    [StructLayout(LayoutKind.Sequential)]
    struct JOBOBJECT_BASIC_LIMIT_INFORMATION {
        public long PerProcessUserTimeLimit, PerJobUserTimeLimit; public uint LimitFlags;
        public UIntPtr MinimumWorkingSetSize, MaximumWorkingSetSize; public uint ActiveProcessLimit;
        public UIntPtr Affinity; public uint PriorityClass, SchedulingClass;
    }
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateJobObject(IntPtr sa, string name);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool SetInformationJobObject(IntPtr job, int cls, ref JOBOBJECT_BASIC_LIMIT_INFORMATION info, uint len);
    [DllImport("kernel32.dll", SetLastError = true)] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr proc);
    [DllImport("kernel32.dll")] static extern uint ResumeThread(IntPtr h);
    const uint LIMIT_PRIORITY_CLASS = 0x20, BELOW_NORMAL = 0x4000, CREATE_SUSPENDED = 0x4;
    static IntPtr LowJob() {
        IntPtr job = CreateJobObject(IntPtr.Zero, null);
        if (job == IntPtr.Zero) return IntPtr.Zero;
        JOBOBJECT_BASIC_LIMIT_INFORMATION info = new JOBOBJECT_BASIC_LIMIT_INFORMATION();
        info.LimitFlags = LIMIT_PRIORITY_CLASS; info.PriorityClass = BELOW_NORMAL;
        SetInformationJobObject(job, 2, ref info, (uint)Marshal.SizeOf(typeof(JOBOBJECT_BASIC_LIMIT_INFORMATION)));
        return job;
    }
    // Starts `cmdline` suspended (inheriting the console/std handles), puts it in a low job, resumes, waits.
    public static int RunLow(string cmdline, string cwd) {
        STARTUPINFO si = new STARTUPINFO();
        si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
        PROCESS_INFORMATION pi;
        if (!CreateProcess(null, cmdline, IntPtr.Zero, IntPtr.Zero, true, CREATE_SUSPENDED | BELOW_NORMAL, IntPtr.Zero, cwd, ref si, out pi))
            throw new Win32Exception();
        IntPtr job = LowJob();
        if (job != IntPtr.Zero) AssignProcessToJobObject(job, pi.hProcess);
        ResumeThread(pi.hThread);
        WaitForSingleObject(pi.hProcess, 0xFFFFFFFF);
        uint code; GetExitCodeProcess(pi.hProcess, out code);
        CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
        if (job != IntPtr.Zero) CloseHandle(job);
        return (int)code;
    }
    public static int Run(string desktop, string cmdline, string cwd, uint timeoutMs) {
        IntPtr d = CreateDesktop(desktop, IntPtr.Zero, IntPtr.Zero, 0, 0x10000000u, IntPtr.Zero);
        if (d == IntPtr.Zero) throw new Win32Exception();
        try {
            STARTUPINFO si = new STARTUPINFO();
            si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
            si.lpDesktop = "WinSta0\\" + desktop;
            PROCESS_INFORMATION pi;
            if (!CreateProcess(null, cmdline, IntPtr.Zero, IntPtr.Zero, false, 0x08000000u | CREATE_SUSPENDED | BELOW_NORMAL, IntPtr.Zero, cwd, ref si, out pi))
                throw new Win32Exception();
            IntPtr job = LowJob();
            if (job != IntPtr.Zero) AssignProcessToJobObject(job, pi.hProcess);
            ResumeThread(pi.hThread);
            uint w = WaitForSingleObject(pi.hProcess, timeoutMs);
            if (w != 0) { TerminateProcess(pi.hProcess, 124); WaitForSingleObject(pi.hProcess, 5000); }
            uint code; GetExitCodeProcess(pi.hProcess, out code);
            CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
            if (job != IntPtr.Zero) CloseHandle(job);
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
    $code = [RLHiddenDesktop2]::Run('ReflexLaneHarness', $cmd, $Root, [uint32]($TimeoutSec * 1000))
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
    # D-123: below-normal priority job (see RLHiddenDesktop2.RunLow); output goes straight to
    # this console.
    $cmd = ((@($exe) + @($argList)) | ForEach-Object { ConvertTo-CmdArg $_ }) -join ' '
    [Console]::Out.Flush()
    return [RLHiddenDesktop2]::RunLow($cmd, (Get-Location).Path)
}
