<#
.SYNOPSIS
  Installs the Chainabit CLI for the current Windows user. No admin rights needed.

.DESCRIPTION
  Works on Windows PowerShell 3.0 and newer (5.1 is the Windows 10 and 11 default) and
  on PowerShell 7. The Chainabit CLI itself needs Node.js 20 or newer, which in turn needs
  Windows 10 / Server 2016 or newer: on older Windows this script stops with a clear message.

  What it does, all inside your user profile:
    1. checks Windows and Node.js versions, and finds npm;
    2. installs @chainabit/cli with npm into  %LOCALAPPDATA%\Chainabit\cli;
    3. writes chainabit.cmd and cb.cmd (plus a sh launcher for Git Bash) into
       %LOCALAPPDATA%\Chainabit\bin. These are .cmd launchers on purpose: PowerShell's
       execution policy (Restricted is the Windows 10 client default) blocks .ps1 launchers
       but never .cmd files;
    4. adds that bin folder to your USER Path in the registry, keeping its REG_EXPAND_SZ type,
       with no length limit (this is not setx, which truncates at 1024 characters), and tells
       running programs about the change;
    5. runs `chainabit --version` to prove it works.
  It never touches the machine Path, the execution policy, or ~\.chainabit (your login).

  Run it from a file that PowerShell may not run? Use the one-liner, which is not a file:
    irm https://raw.githubusercontent.com/Chainabit/cli/main/install.ps1 | iex
  With options:
    & ([scriptblock]::Create((irm https://raw.githubusercontent.com/Chainabit/cli/main/install.ps1))) -Version 2.3.0

.PARAMETER Version
  npm version or dist-tag to install. Default: latest.
.PARAMETER Package
  A full npm package spec or a path to a .tgz, instead of @chainabit/cli@Version (for tests and offline installs).
.PARAMETER InstallRoot
  Where the CLI lives. Default: %LOCALAPPDATA%\Chainabit.
.PARAMETER Uninstall
  Removes the CLI, its launchers and its Path entry. Keeps ~\.chainabit.
.PARAMETER EnvironmentKey
  Registry key under HKCU that holds the user Path. Only tests change this from 'Environment'.
#>
param(
  [string]$Version = 'latest',
  [string]$Package = '',
  [string]$InstallRoot = '',
  [switch]$Uninstall,
  [string]$EnvironmentKey = 'Environment'
)

$ErrorActionPreference = 'Stop'
$MinNodeMajor = 20

function Say([string]$Text, [string]$Color = '') {
  if ($Color) { Write-Host $Text -ForegroundColor $Color } else { Write-Host $Text }
}

# A failure the user can act on: message, never a stack trace.
function Stop-Install([string]$Message) {
  $e = New-Object System.Exception($Message)
  $e.Data['friendly'] = $true
  throw $e
}

function Test-OsSupported([Version]$OsVersion = [Environment]::OSVersion.Version, [Version]$PsVersion = $PSVersionTable.PSVersion, [string]$OsName = $env:OS) {
  if ($OsName -ne 'Windows_NT') {
    Stop-Install 'This installer is for Windows. On macOS or Linux run: npm install -g @chainabit/cli'
  }
  $v = $OsVersion
  if ($v.Major -lt 10) {
    Stop-Install ("Windows $($v.Major).$($v.Minor) is not supported. The Chainabit CLI needs Node.js $MinNodeMajor or newer, " +
      "and Node.js $MinNodeMajor+ runs only on Windows 10 / Windows Server 2016 or newer (see the platform table in https://github.com/nodejs/node/blob/main/BUILDING.md). " +
      "Windows 7, 8 and 8.1 cannot run it. Use Chainabit in the browser, or install the CLI on a computer with Windows 10 or newer.")
  }
  if ($PsVersion.Major -lt 3) {
    Stop-Install ("Windows PowerShell $PsVersion is too old for this installer (3.0 or newer is needed). " +
      "Install Windows Management Framework 5.1, or open Windows PowerShell on Windows 10 or newer.")
  }
}

function Find-Node {
  $cmd = Get-Command node.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $cmd) {
    Stop-Install ("Node.js was not found on PATH. Install Node.js $MinNodeMajor or newer (LTS) from https://nodejs.org, " +
      "or run: winget install OpenJS.NodeJS.LTS . Then open a NEW PowerShell window and run this installer again.")
  }
  $raw = (& $cmd.Source -p 'process.versions.node' 2>$null | Select-Object -First 1)
  $major = 0
  if (-not $raw -or -not [int]::TryParse(($raw -split '\.')[0], [ref]$major)) {
    Stop-Install "Could not read the version of $($cmd.Source). Reinstall Node.js $MinNodeMajor or newer from https://nodejs.org."
  }
  if ($major -lt $MinNodeMajor) {
    Stop-Install ("Node.js $raw is too old: the Chainabit CLI needs Node.js $MinNodeMajor or newer. " +
      "Install the current LTS from https://nodejs.org (or: winget install OpenJS.NodeJS.LTS), open a NEW PowerShell window and run this installer again.")
  }
  return @{ Path = $cmd.Source; Version = $raw }
}

# npm.cmd, never "npm": PowerShell resolves "npm" to npm.ps1, which a Restricted policy blocks.
function Find-Npm([string]$NodePath) {
  $beside = Join-Path (Split-Path -Parent $NodePath) 'npm.cmd'
  if (Test-Path -LiteralPath $beside) { return $beside }
  $cmd = Get-Command npm.cmd -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($cmd) { return $cmd.Source }
  Stop-Install 'npm was not found next to Node.js. Reinstall Node.js from https://nodejs.org (it includes npm), then run this installer again.'
}

function ConvertTo-ArgText([string]$Value) {
  if ($Value -match '[\s"]') { return '"' + ($Value -replace '"', '\"') + '"' }
  return $Value
}

function Invoke-Native([string]$File, [string[]]$Arguments) {
  $log = [System.IO.Path]::GetTempFileName()
  $err = [System.IO.Path]::GetTempFileName()
  try {
    $argText = ($Arguments | ForEach-Object { ConvertTo-ArgText $_ }) -join ' '
    $p = Start-Process -FilePath $File -ArgumentList $argText -Wait -PassThru -NoNewWindow `
      -RedirectStandardOutput $log -RedirectStandardError $err
    $text = ((Get-Content -LiteralPath $log -ErrorAction SilentlyContinue) + (Get-Content -LiteralPath $err -ErrorAction SilentlyContinue)) -join "`n"
    return @{ Code = $p.ExitCode; Output = $text.Trim() }
  } finally {
    Remove-Item -LiteralPath $log, $err -Force -ErrorAction SilentlyContinue
  }
}

function Write-TextFile([string]$Path, [string]$Text) {
  # ASCII, no BOM: cmd.exe and sh both choke on a BOM, and the launchers only hold ASCII.
  [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.ASCIIEncoding))
}

function Get-EntryKey([string]$Entry) {
  $x = [Environment]::ExpandEnvironmentVariables($Entry.Trim().Trim('"')).Replace('/', '\').TrimEnd('\')
  return $x.ToUpperInvariant()
}

function Read-UserPath {
  $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($EnvironmentKey)
  try {
    # DoNotExpandEnvironmentNames keeps %USERPROFILE%-style entries other tools put there.
    return [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
  } finally { $key.Close() }
}

function Write-UserPath([string]$Value) {
  $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($EnvironmentKey)
  try { $key.SetValue('Path', $Value, [Microsoft.Win32.RegistryValueKind]::ExpandString) } finally { $key.Close() }
}

function Send-EnvironmentChange {
  if ($EnvironmentKey -ne 'Environment') { return }
  try {
    if (-not ('Chainabit.NativeBroadcast' -as [type])) {
      Add-Type -Namespace Chainabit -Name NativeBroadcast -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll", SetLastError = true, CharSet = System.Runtime.InteropServices.CharSet.Auto)]
public static extern System.IntPtr SendMessageTimeout(System.IntPtr hWnd, uint Msg, System.UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out System.UIntPtr lpdwResult);
'@
    }
    $result = [UIntPtr]::Zero
    [void][Chainabit.NativeBroadcast]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 5000, [ref]$result)
  } catch {
    # Constrained language mode or similar: the registry is already updated; new terminals still see it.
  }
}

function Add-UserPathEntry([string]$Dir, [string]$BackupDir) {
  $current = Read-UserPath
  $entries = @($current -split ';' | Where-Object { $_.Trim() -ne '' })
  $want = Get-EntryKey $Dir
  foreach ($e in $entries) { if ((Get-EntryKey $e) -eq $want) { return $false } }
  if ($current) {
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
    $stamp = (Get-Date).ToString('yyyyMMdd-HHmmss')
    Write-TextFile (Join-Path $BackupDir "user-path-before-$stamp.txt") $current
  }
  Write-UserPath ((@($Dir) + $entries) -join ';')
  Send-EnvironmentChange
  return $true
}

function Remove-UserPathEntry([string]$Dir) {
  $current = Read-UserPath
  $entries = @($current -split ';' | Where-Object { $_.Trim() -ne '' })
  $want = Get-EntryKey $Dir
  $kept = @($entries | Where-Object { (Get-EntryKey $_) -ne $want })
  if ($kept.Count -eq $entries.Count) { return $false }
  Write-UserPath ($kept -join ';')
  Send-EnvironmentChange
  return $true
}

function Update-SessionPath([string]$Dir) {
  $want = Get-EntryKey $Dir
  foreach ($e in @($env:Path -split ';')) { if ($e -and (Get-EntryKey $e) -eq $want) { return } }
  $env:Path = "$Dir;$env:Path"
}

function Install-Chainabit {
  Test-OsSupported
  $root = $InstallRoot
  if (-not $root) {
    $base = $env:LOCALAPPDATA
    if (-not $base) { $base = Join-Path $env:USERPROFILE 'AppData\Local' }
    $root = Join-Path $base 'Chainabit'
  }
  $cliDir = Join-Path $root 'cli'
  $binDir = Join-Path $root 'bin'

  if ($Uninstall) {
    foreach ($f in 'chainabit.cmd', 'cb.cmd', 'chainabit', 'cb') { Remove-Item -LiteralPath (Join-Path $binDir $f) -Force -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $cliDir) { Remove-Item -LiteralPath $cliDir -Recurse -Force }
    $removed = Remove-UserPathEntry $binDir
    Remove-Item -LiteralPath $binDir -Force -ErrorAction SilentlyContinue
    Say 'Chainabit CLI removed.' 'Green'
    if ($removed) { Say "Removed $binDir from your user Path. Open a new terminal to see it." }
    Say 'Your login and settings in ~\.chainabit were kept.'
    return 0
  }

  Say 'Checking this computer...'
  $node = Find-Node
  $npm = Find-Npm $node.Path
  Say "  Windows $([Environment]::OSVersion.Version), PowerShell $($PSVersionTable.PSVersion), Node.js $($node.Version)"

  New-Item -ItemType Directory -Force -Path $cliDir, $binDir | Out-Null
  $pkgJson = Join-Path $cliDir 'package.json'
  if (-not (Test-Path -LiteralPath $pkgJson)) { Write-TextFile $pkgJson '{"name":"chainabit-install","private":true}' }

  $spec = $Package
  if (-not $spec) { $spec = "@chainabit/cli@$Version" }
  Say "Installing $spec ..."
  $r = Invoke-Native $npm @('install', $spec, '--prefix', $cliDir, '--no-fund', '--no-audit', '--no-package-lock', '--ignore-scripts', '--loglevel', 'error')
  if ($r.Code -ne 0) {
    Stop-Install ("npm could not install the CLI (exit $($r.Code)). Details:`n$($r.Output)`n" +
      'Check your internet connection and any proxy/registry settings in your .npmrc, then run this installer again.')
  }

  $pkgDir = Join-Path $cliDir 'node_modules\@chainabit\cli'
  $manifest = Get-Content -LiteralPath (Join-Path $pkgDir 'package.json') -Raw | ConvertFrom-Json
  $binRel = $manifest.bin
  if ($binRel -isnot [string]) { $binRel = $manifest.bin.chainabit }
  if (-not $binRel) { Stop-Install 'The installed package has no chainabit entry point. Please report this at https://github.com/Chainabit/cli/issues' }
  $relEntry = 'node_modules\@chainabit\cli\' + ($binRel -replace '^\./', '' -replace '/', '\')

  # Launchers: %~dp0 keeps the file ASCII even when the profile path has non-ASCII letters.
  $cmdText = "@echo off`r`n" +
    "where node >nul 2>nul`r`n" +
    "if errorlevel 1 (echo chainabit: Node.js $MinNodeMajor or newer was not found on PATH. Install it from https://nodejs.org 1>&2 & exit /b 9009)`r`n" +
    "node `"%~dp0..\cli\$relEntry`" %*`r`n" +
    "exit /b %errorlevel%`r`n"
  Write-TextFile (Join-Path $binDir 'chainabit.cmd') $cmdText
  Write-TextFile (Join-Path $binDir 'cb.cmd') $cmdText
  $shText = "#!/bin/sh`n" +
    "basedir=`$(dirname `"`$(echo `"`$0`" | sed -e 's,\\,/,g')`")`n" +
    "exec node `"`$basedir/../cli/$($relEntry -replace '\\', '/')`" `"`$@`"`n"
  Write-TextFile (Join-Path $binDir 'chainabit') $shText
  Write-TextFile (Join-Path $binDir 'cb') $shText

  $added = Add-UserPathEntry $binDir (Join-Path $root 'backups')
  Update-SessionPath $binDir

  $check = Invoke-Native 'cmd.exe' @('/d', '/c', (Join-Path $binDir 'chainabit.cmd'), '--version')
  if ($check.Code -ne 0) {
    Stop-Install ("Installed, but `chainabit --version` failed (exit $($check.Code)):`n$($check.Output)`n" +
      "Run `"$(Join-Path $binDir 'chainabit.cmd') doctor`" and send the output to support.")
  }
  $shown = ($check.Output -split "`n" | Select-Object -Last 1).Trim()

  Say ''
  Say "Chainabit CLI $shown is installed." 'Green'
  if ($added) { Say "Added to your user Path: $binDir" } else { Say "Your user Path already had $binDir" }
  if ($PSCommandPath) {
    Say 'Open a NEW terminal window, then run: chainabit --version' 'Yellow'
    Say "To use it in this window right now: `$env:Path = `"$binDir;`$env:Path`""
  } else {
    Say 'You can run it in this window now: chainabit --version'
    Say 'Other terminals that were already open need to be reopened to see the new Path.'
  }
  Say 'Next: chainabit auth login    (and chainabit doctor if anything is off)'
  return 0
}

$exitCode = 1
try {
  $exitCode = Install-Chainabit
} catch {
  if ($_.Exception.Data['friendly']) {
    Say ''
    Say "Chainabit installer: $($_.Exception.Message)" 'Red'
  } else {
    Say ''
    Say "Chainabit installer failed unexpectedly: $($_.Exception.Message)" 'Red'
    Say 'Nothing outside your user profile was changed. Please report this at https://github.com/Chainabit/cli/issues' 'Red'
  }
  $exitCode = 1
}
# A file run may exit; an `irm | iex` run must not, or it would close the user's window.
if ($PSCommandPath) { exit $exitCode }
