param([switch]$SkipInstall, [string]$OutputPath = 'artex.exe')

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$oldExport = $env:NEXT_EXPORT
$oldCgo = $env:CGO_ENABLED
Push-Location $root
try {
    Push-Location (Join-Path $root 'web')
    try {
        if (-not $SkipInstall) {
            & npm.cmd ci --no-audit --no-fund
            if ($LASTEXITCODE -ne 0) { throw 'npm ci failed' }
        }
        & npm.cmd test
        if ($LASTEXITCODE -ne 0) { throw 'Frontend tests failed' }
        $env:NEXT_EXPORT = '1'
        & npm.cmd run build
        if ($LASTEXITCODE -ne 0) { throw 'Frontend build failed' }
    } finally { Pop-Location }

    $embedded = Join-Path $root 'server/webui/dist'
    if (Test-Path -LiteralPath $embedded) {
        # This exact directory contains only ignored, generated frontend assets.
        Remove-Item -LiteralPath $embedded -Recurse -Force
    }
    New-Item -ItemType Directory -Path $embedded -Force | Out-Null
    Copy-Item -Path (Join-Path $root 'web/out/*') -Destination $embedded -Recurse
    $revision = (& git rev-parse --short HEAD).Trim()
    if ($LASTEXITCODE -ne 0) { throw 'Cannot determine build revision' }
    $env:CGO_ENABLED = '0'
    & go build -trimpath -tags embedui -ldflags "-s -w -X main.version=dev-$revision" -o $OutputPath ./cmd/artex
    if ($LASTEXITCODE -ne 0) { throw 'Go build failed' }
    Write-Host "Built $OutputPath (dev-$revision)"
} finally {
    $env:NEXT_EXPORT = $oldExport
    $env:CGO_ENABLED = $oldCgo
    Pop-Location
}
