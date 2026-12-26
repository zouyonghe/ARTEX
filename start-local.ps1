param([switch]$Stop)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$runtime = Join-Path $root '.runtime'
$pgCtl = Join-Path $runtime 'postgresql/pgsql/bin/pg_ctl.exe'
$pgData = Join-Path $runtime 'postgres-data'
$pidFile = Join-Path $runtime 'supervisor.pid'
$logs = Join-Path $runtime 'logs'

function Get-LocalSupervisor {
    if (-not (Test-Path -LiteralPath $pidFile)) { return $null }
    $supervisorId = [int](Get-Content -LiteralPath $pidFile -Raw).Trim()
    $process = Get-CimInstance Win32_Process -Filter "ProcessId = $supervisorId"
    $launcher = Join-Path $root 'start.bat'
    if ($process -and $process.Name -eq 'cmd.exe' -and
        $process.CommandLine.IndexOf($launcher, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        return $process
    }
    return $null
}

if (-not (Test-Path -LiteralPath $pgCtl)) { throw 'Portable PostgreSQL is missing; see WINDOWS-LOCAL.md.' }
if (-not (Test-Path -LiteralPath (Join-Path $pgData 'PG_VERSION'))) { throw 'Local PostgreSQL cluster is not initialized.' }
$running = Get-LocalSupervisor
if ($Stop) {
    if ($running) {
        & taskkill.exe /PID $running.ProcessId /T /F | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Cannot stop the ARTEX supervisor' }
    }
    if (Test-Path -LiteralPath $pidFile) { Remove-Item -LiteralPath $pidFile }
    & $pgCtl status -D $pgData *> $null
    if ($LASTEXITCODE -eq 0) {
        & $pgCtl stop -D $pgData -m fast -w
        if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL shutdown failed' }
    }
    Write-Host 'ARTEX and its local PostgreSQL cluster stopped.'
    exit 0
}

if ($running) {
    try { $health = Invoke-RestMethod 'http://127.0.0.1:8787/api/health' -TimeoutSec 3 }
    catch { throw 'ARTEX supervisor exists but the service is unhealthy; inspect .runtime/logs.' }
    if (-not $health.ok) { throw 'ARTEX reported an unhealthy state; inspect .runtime/logs.' }
    Write-Host 'ARTEX is healthy and already running: http://127.0.0.1:8787'
    exit 0
}
foreach ($file in @('artex.exe', 'config.json')) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $file))) { throw "Missing $file; see WINDOWS-LOCAL.md." }
}
if (Get-NetTCPConnection -State Listen -LocalPort 8787 -ErrorAction SilentlyContinue) {
    throw 'Port 8787 is already occupied by another process.'
}
New-Item -ItemType Directory -Path $logs -Force | Out-Null
& $pgCtl status -D $pgData *> $null
if ($LASTEXITCODE -ne 0) {
    & $pgCtl start -D $pgData -l (Join-Path $logs 'postgres.log') -w
    if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL startup failed' }
}
$launcher = Join-Path $root 'start.bat'
$oldConfig = $env:ARTEX_CONFIG
$oldDsn = $env:ARTEX_PG_DSN
$oldSkills = $env:ARTEX_SKILL_DIR
try {
    $env:ARTEX_CONFIG = Join-Path $root 'config.json'
    $env:ARTEX_PG_DSN = $null
    $env:ARTEX_SKILL_DIR = Join-Path $root 'skills'
    $process = Start-Process -FilePath $env:ComSpec -ArgumentList "/d /s /c `"`"$launcher`" -addr 127.0.0.1:8787`"" -WorkingDirectory $root -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $logs 'artex.stdout.log') -RedirectStandardError (Join-Path $logs 'artex.stderr.log')
} finally {
    $env:ARTEX_CONFIG = $oldConfig
    $env:ARTEX_PG_DSN = $oldDsn
    $env:ARTEX_SKILL_DIR = $oldSkills
}
Set-Content -LiteralPath $pidFile -Value $process.Id -Encoding ascii
for ($attempt = 0; $attempt -lt 30; $attempt++) {
    try {
        $health = Invoke-RestMethod 'http://127.0.0.1:8787/api/health' -TimeoutSec 2
        if ($health.ok) { Write-Host 'ARTEX ready: http://127.0.0.1:8787'; exit 0 }
    } catch { }
    if ($process.HasExited) { throw 'ARTEX supervisor exited; inspect .runtime/logs.' }
    Start-Sleep -Seconds 1
}
throw 'ARTEX did not become healthy; inspect .runtime/logs. The supervisor remains running.'
