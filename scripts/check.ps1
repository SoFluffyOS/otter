param(
    [switch]$Shared,
    [switch]$BuildApk,
    [switch]$BuildWeb,
    [switch]$BuildWindows,
    [switch]$Offline
)
$ErrorActionPreference = 'Stop'

function Invoke-OtterCheck([string]$Tool, [string[]]$Arguments) {
    # Windows PowerShell may redirect a native warning to its error stream.
    $ErrorActionPreference = 'Continue'
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Tool $Arguments failed" }
}

Push-Location (Join-Path $PSScriptRoot '..')
try {
    if (-not (Test-Path -LiteralPath 'packages/fluffy_desktop/pubspec.yaml')) {
        throw 'Initialize the local Fluffy Desktop submodule first. See README.md.'
    }
    if ($Shared) {
        & ./packages/fluffy_desktop/scripts/check.ps1 -BuildWeb:$BuildWeb -Offline:$Offline -BuildWindows:$BuildWindows
    }

    # The UI is built on sofluffy_ui alone.
    $material = Get-ChildItem apps/otter, modules/desktop -Recurse -Include *.dart, pubspec.yaml |
        Where-Object FullName -NotMatch '[\\/](build|\.dart_tool|ephemeral)[\\/]' |
        Select-String -Pattern 'material_ui|cupertino_ui|package:flutter/(material|cupertino)'
    if ($material) { throw "Use sofluffy_ui instead of Material or Cupertino.`n$($material -join "`n")" }

    $resolve = @('pub', 'get')
    if ($Offline) { $resolve += '--offline' }
    Invoke-OtterCheck flutter $resolve
    Invoke-OtterCheck dart @('format', '--output=none', '--set-exit-if-changed', 'apps/otter/lib', 'apps/otter/test', 'apps/otter/integration_test', 'modules/desktop/lib', 'modules/desktop/test')
    Invoke-OtterCheck dart @('analyze', '--fatal-infos', 'apps/otter', 'modules/desktop')
    foreach ($member in @('modules/desktop', 'apps/otter')) {
        Write-Host "Testing $member"
        Push-Location $member
        try {
            Invoke-OtterCheck flutter @('test', '--no-pub', '--reporter', 'expanded')
        } finally { Pop-Location }
    }

    Set-Location apps/otter
    if ($BuildApk) {
        Invoke-OtterCheck flutter @('build', 'apk', '--debug', '--no-pub')
    }
    if ($BuildWeb) {
        Invoke-OtterCheck flutter @('build', 'web', '--release', '--no-pub', '--no-web-resources-cdn', '--no-wasm-dry-run')
    }
    if ($BuildWindows) {
        Invoke-OtterCheck flutter @('build', 'windows', '--release', '--no-pub')
    }
} finally { Pop-Location }
