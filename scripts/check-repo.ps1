# Repository health check (zero external dependencies)
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check-repo.ps1
#        pwsh -NoProfile -File ./scripts/check-repo.ps1
# Exit: 0=PASS 1=FAIL
#
# Checks performed:
#   1. Required template files and folders exist
#   2. Every .ps1 file parses (PowerShell 5.1 and 7 compatible parser API)
#   3. memory/check-memory.ps1 passes on the bundled template
#   4. High-confidence secrets and local absolute paths are not committed
#   5. VERSION matches the newest entry in CHANGELOG.md

$ErrorActionPreference = 'Stop'

try {
  if ([Console]::IsOutputRedirected) {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
  }
} catch {
  # Console may be unavailable; keep going.
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$fail = New-Object System.Collections.Generic.List[string]
$warn = New-Object System.Collections.Generic.List[string]

# --- 1. required structure ---
$requiredFiles = @(
  'README.md',
  'LICENSE',
  'CHANGELOG.md',
  'VERSION',
  '.gitignore',
  'AGENTS.example.md',
  'install.ps1',
  'scripts/check-repo.ps1',
  'tests/test_hook.py',
  'docs/github-description.md',
  'hooks/pre_tool_guard.py',
  'memory/MEMORY.md',
  'memory/RULES.md',
  'memory/check-memory.ps1',
  'memory/ARCHIVE/.gitkeep',
  'memory/spaces/人设.md',
  'memory/spaces/任务要求.md',
  'memory/spaces/出国申请.md',
  'memory/spaces/学业.md',
  'memory/spaces/工具与环境.md',
  'memory/spaces/竞赛.md',
  'memory/spaces/项目.md',
  '.github/workflows/ci.yml'
)
foreach ($rel in $requiredFiles) {
  $full = Join-Path $repoRoot ($rel -replace '/', [IO.Path]::DirectorySeparatorChar)
  if (-not (Test-Path -LiteralPath $full)) { [void]$fail.Add(('missing required file: {0}' -f $rel)) }
}

# --- 2. PowerShell syntax parse ---
$psFiles = Get-ChildItem -LiteralPath $repoRoot -Recurse -File -Filter '*.ps1' |
  Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' }
foreach ($f in $psFiles) {
  $tokens = $null
  $errors = $null
  [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errors)
  foreach ($e in $errors) {
    [void]$fail.Add(('syntax error {0}:L{1}: {2}' -f $f.Name, $e.Extent.StartLineNumber, $e.Message))
  }
}

# --- 3. bundled memory template must pass its own checker ---
$checker = Join-Path $repoRoot 'memory/check-memory.ps1'
if (Test-Path -LiteralPath $checker) {
  $hostExe = $null
  try { $hostExe = (Get-Process -Id $PID).Path } catch { $hostExe = $null }
  if (-not $hostExe -or -not (Test-Path -LiteralPath $hostExe)) {
    foreach ($name in @('pwsh.exe', 'powershell.exe')) {
      $cmd = Get-Command $name -ErrorAction SilentlyContinue
      if ($cmd) { $hostExe = $cmd.Source; break }
    }
  }
  if ($hostExe) {
    & $hostExe -NoProfile -ExecutionPolicy Bypass -File $checker | Out-Null
    if ($LASTEXITCODE -ne 0) { [void]$fail.Add('memory/check-memory.ps1 reported FAIL') }
  } else {
    [void]$warn.Add('no PowerShell executable found to run check-memory.ps1')
  }
}

# --- 4. sensitive data scan ---
# Only high-confidence secrets: they must not appear in any committed file.
# README.md and docs/ intentionally document the scan command itself, so the
# generic "name = value" shape is only enforced on memory/ and hooks/.
$hardPatterns = @(
  '-----BEGIN [A-Z ]*PRIVATE KEY-----',
  '\bsk-[A-Za-z0-9]{20,}',
  '\bghp_[A-Za-z0-9]{20,}',
  '\bgithub_pat_[A-Za-z0-9_]{20,}',
  '\bxox[abprs]-[A-Za-z0-9-]{10,}',
  '\bAKIA[0-9A-Z]{16}\b'
)
$softPatterns = @(
  '(?i)(?:api[_-]?key|[t]oken|secret|access[_-]?key)\s*[:=]\s*["'']?[A-Za-z0-9_\-./+=]{16,}'
)
$personalPathPatterns = @(
  '[A-Za-z]:\\Users\\[^\\\s]+',
  '(?i)\b(?:[t]oken|passwd)\s*[:=]\s*\S+'
)

$allFiles = Get-ChildItem -LiteralPath $repoRoot -Recurse -File -Force |
  Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' -and $_.Name -notmatch '\.(png|jpg|jpeg|gif|zip|pdf)$' }
foreach ($f in $allFiles) {
  $rel = $f.FullName.Substring($repoRoot.Length).TrimStart('\', '/') -replace '\\', '/'
  $lines = [IO.File]::ReadAllLines($f.FullName, [Text.Encoding]::UTF8)
  $isDoc = ($rel -eq 'README.md') -or ($rel -like 'docs/*')
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $ln = $lines[$i]
    foreach ($p in $hardPatterns) {
      if ($ln -match $p) { [void]$fail.Add(('sensitive pattern in {0}:L{1}' -f $rel, ($i + 1))); break }
    }
    if (-not $isDoc) {
      foreach ($p in $softPatterns) {
        if ($ln -match $p) { [void]$fail.Add(('possible secret in {0}:L{1}' -f $rel, ($i + 1))); break }
      }
      foreach ($p in $personalPathPatterns) {
        if ($ln -match $p) { [void]$fail.Add(('personal absolute path in {0}:L{1}' -f $rel, ($i + 1))); break }
      }
    }
  }
}

# --- 5. version consistency ---
$versionFile = Join-Path $repoRoot 'VERSION'
$changelog = Join-Path $repoRoot 'CHANGELOG.md'
if ((Test-Path -LiteralPath $versionFile) -and (Test-Path -LiteralPath $changelog)) {
  $version = ([IO.File]::ReadAllText($versionFile, [Text.Encoding]::UTF8)).Trim()
  $logText = [IO.File]::ReadAllText($changelog, [Text.Encoding]::UTF8)
  if ($version -and ($logText -notmatch ('\[{0}\]' -f [regex]::Escape($version)))) {
    [void]$fail.Add(('VERSION {0} has no matching CHANGELOG entry' -f $version))
  }
}

Write-Output ('SCANNED FILES: {0}' -f $allFiles.Count)
Write-Output ('PS1 PARSED: {0}' -f $psFiles.Count)
if ($warn.Count -gt 0) { Write-Output ('WARN: ' + ($warn -join '; ')) }
if ($fail.Count -gt 0) {
  Write-Output ('FAIL: ' + ($fail -join '; '))
  exit 1
}
Write-Output 'PASS: repository OK'
exit 0
