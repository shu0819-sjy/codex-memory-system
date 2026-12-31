param(
  [string]$InstallRoot = (Join-Path ([Environment]::GetFolderPath('UserProfile')) '.codex-memory'),
  [switch]$Force
)

$ErrorActionPreference = 'Stop'
$sourceRoot = Join-Path $PSScriptRoot 'memory'
$marker = Join-Path $InstallRoot '.codex-memory-template'
$backup = $null

# Windows PowerShell 5.1 defaults to the OEM code page (936 on zh-CN), which
# corrupts non-ASCII output and writes mojibake into redirected logs. Switch the
# console to UTF-8 when stdout is captured so both 5.1 and 7 print correctly.
try {
  if ([Console]::IsOutputRedirected) {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
  }
} catch {
  # Console may be unavailable (non-interactive host); keep going.
}

if (-not (Test-Path -LiteralPath (Join-Path $sourceRoot 'MEMORY.md'))) {
  throw 'Template is incomplete: memory/MEMORY.md was not found.'
}

if ((Test-Path -LiteralPath $InstallRoot) -and -not $Force) {
  throw "Target already exists: $InstallRoot. Re-run with -Force to back it up and replace it."
}

if (Test-Path -LiteralPath $InstallRoot) {
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $backup = "$InstallRoot.bak-$stamp"
  Move-Item -LiteralPath $InstallRoot -Destination $backup
  Write-Output "Backed up existing directory: $backup"
}

try {
  New-Item -ItemType Directory -Path $InstallRoot -Force | Out-Null
  Get-ChildItem -LiteralPath $sourceRoot -Force | Copy-Item -Destination $InstallRoot -Recurse -Force
  [IO.File]::WriteAllText($marker, 'Installed from codex-memory-system template.', (New-Object System.Text.UTF8Encoding $false))

  $checker = Join-Path $InstallRoot 'check-memory.ps1'
  if (-not (Test-Path -LiteralPath $checker)) {
    throw "Template is incomplete: check-memory.ps1 was not copied to $InstallRoot."
  }

  # Run the checker in a child PowerShell process. check-memory.ps1 calls `exit`,
  # so it cannot run in-process without killing the installer before rollback.
  # Prefer the executable of the current host so PowerShell 7-only machines
  # (no powershell.exe) still work, and fall back to whichever is on PATH.
  $hostExe = $null
  try { $hostExe = (Get-Process -Id $PID).Path } catch { $hostExe = $null }
  if (-not $hostExe -or -not (Test-Path -LiteralPath $hostExe)) {
    foreach ($candidate in @('pwsh.exe', 'powershell.exe')) {
      $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
      if ($cmd) { $hostExe = $cmd.Source; break }
    }
  }
  if (-not $hostExe) {
    throw 'Unable to locate a PowerShell executable for the post-install check.'
  }

  & $hostExe -NoProfile -ExecutionPolicy Bypass -File $checker
  if ($LASTEXITCODE -ne 0) {
    throw "Post-install check failed with exit code: $LASTEXITCODE"
  }
} catch {
  if (Test-Path -LiteralPath $InstallRoot) {
    Remove-Item -LiteralPath $InstallRoot -Recurse -Force
  }
  if ($backup -and (Test-Path -LiteralPath $backup)) {
    Move-Item -LiteralPath $backup -Destination $InstallRoot
    Write-Output "Restored previous installation: $InstallRoot"
  }
  throw
}

Write-Output "Installation complete: $InstallRoot"
Write-Output 'Next: connect MEMORY.md and RULES.md to your AGENTS.md or workflow.'
