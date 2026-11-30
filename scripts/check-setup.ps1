# Checks that this machine is ready for the workshop. Changes nothing.
# Run from the repo folder, in PowerShell:   powershell -ExecutionPolicy Bypass -File scripts\check-setup.ps1
$ErrorActionPreference = 'Continue'
$fail = 0
function Pass($msg) { Write-Host "[ OK ] $msg" -ForegroundColor Green }
function Fail($msg, $fix) { Write-Host "[FAIL] $msg" -ForegroundColor Red; Write-Host "       fix: $fix"; $script:fail++ }
function Version-Of($cmd, $arg) {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { return $null }
  try { return (& $cmd $arg 2>&1 | Out-String).Trim() } catch { return $null }
}

$git = Version-Of 'git' '--version'
if ($git) { Pass $git } else { Fail 'git not found' 'install Git for Windows (git-scm.com), then open a NEW terminal' }

$claude = Version-Of 'claude' '--version'
if ($claude) { Pass "claude $claude" } else { Fail 'claude not found' 'irm https://claude.ai/install.ps1 | iex   then open a NEW terminal' }

$isPy = Test-Path 'pyproject.toml'
$isTs = Test-Path 'package.json'
if (-not ($isPy -or $isTs)) { Fail 'not in a roombook folder' 'cd into your roombook-py or roombook-ts clone first' }

if ($isPy) {
  $py = $null
  foreach ($c in 'python', 'py') { if (-not $py) { $v = Version-Of $c '--version'; if ($v -match 'Python 3\.(\d+)') { $py = @($c, $v, [int]$Matches[1]) } } }
  if (-not $py) { Fail 'Python 3 not found (the Microsoft Store "python" alias does not count)' 'install Python 3.11+ from python.org and tick "Add python.exe to PATH"' }
  elseif ($py[2] -lt 11) { Fail "$($py[1]) is too old" 'install Python 3.11 or newer' }
  else {
    Pass $py[1]
    & $py[0] -c "import pytest" 2>$null
    if ($LASTEXITCODE -ne 0) { Fail 'pytest is not installed' "$($py[0]) -m pip install -e `".[dev]`"" }
    else {
      $out = & $py[0] -m pytest -q 2>&1 | Out-String
      if ($LASTEXITCODE -eq 0) { Pass ("tests: " + ($out.Trim() -split "`n")[-1]) } else { Fail 'the repo tests do not pass' "run: $($py[0]) -m pytest -q   and bring the output to the install clinic" }
    }
  }
}
if ($isTs) {
  $node = Version-Of 'node' '--version'
  if (-not $node) { Fail 'node not found' 'install Node.js 20 LTS or newer from nodejs.org, then open a NEW terminal' }
  elseif ([int]($node.TrimStart('v').Split('.')[0]) -lt 20) { Fail "node $node is too old" 'install Node.js 20 or newer' }
  else {
    Pass "node $node"
    if (-not (Test-Path 'node_modules')) { Fail 'node_modules missing' 'npm install' }
    else {
      $out = & npm test 2>&1 | Out-String
      if ($LASTEXITCODE -eq 0) { Pass 'tests: npm test passed' } else { Fail 'the repo tests do not pass' 'run: npm test   and bring the output to the install clinic' }
    }
  }
}

if ($fail -eq 0) { Write-Host "`nReady for the workshop." -ForegroundColor Green; exit 0 }
Write-Host "`n$fail problem(s). Fix them, or bring this screen to the install clinic." -ForegroundColor Red
exit 1
