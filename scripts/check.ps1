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
    if (-not (Test-Path -LiteralPath 'packages/fluffy_desktop/packages/sofluffy_ui/pubspec.yaml')) {
        throw 'Initialize the nested design kit first. Run git submodule update --init --recursive.'
    }
    if ($Shared) {
        & ./packages/fluffy_desktop/scripts/check.ps1 -BuildWeb:$BuildWeb -Offline:$Offline -BuildWindows:$BuildWindows
    }

    # Check owned sources only. Build folders can contain links to the SDK cache.
    $sources = @('apps/otter/lib', 'apps/otter/test', 'apps/otter/integration_test', 'modules/android_apps/lib', 'modules/android_apps/test', 'modules/desktop/lib', 'modules/desktop/test', 'modules/linux_apps/lib', 'modules/linux_apps/test', 'modules/monitor/lib', 'modules/monitor/test', 'modules/runtime/lib', 'modules/runtime/test', 'modules/updates/lib', 'modules/updates/test', 'modules/windows_apps/lib', 'modules/windows_apps/test', 'packages/otter_display/lib', 'packages/otter_install/lib', 'packages/otter_install/test', 'packages/otter_pictures/lib', 'packages/otter_programs/lib', 'packages/otter_programs/test')
    $files = @(Get-Item -Path 'pubspec.yaml', 'apps/otter/pubspec.yaml', 'modules/android_apps/pubspec.yaml', 'modules/desktop/pubspec.yaml', 'modules/linux_apps/pubspec.yaml', 'modules/monitor/pubspec.yaml', 'modules/runtime/pubspec.yaml', 'modules/updates/pubspec.yaml', 'modules/windows_apps/pubspec.yaml', 'packages/otter_display/pubspec.yaml', 'packages/otter_install/pubspec.yaml', 'packages/otter_pictures/pubspec.yaml', 'packages/otter_programs/pubspec.yaml')
    $files += Get-ChildItem -Path $sources -Recurse -File -Filter '*.dart'
    $forbidden = $files | Select-String -Pattern 'material_ui|cupertino_ui|package:flutter/(material|cupertino)|uses-material-design\s*:\s*true'
    if ($forbidden) { throw "Use sofluffy_ui for desktop controls.`n$($forbidden -join "`n")" }
    $screenshots = Get-ChildItem -LiteralPath docs -Recurse -File | Where-Object Extension -Match '^\.(png|jpe?g|webp|gif)$'
    if ($screenshots) { throw "Put screenshots in issue #1, not in the repository.`n$($screenshots -join "`n")" }

    $resolve = @('pub', 'get', '--enforce-lockfile')
    if ($Offline) { $resolve += '--offline' }
    Invoke-OtterCheck flutter $resolve
    Invoke-OtterCheck dart @('format', '--output=none', '--set-exit-if-changed', 'apps/otter/lib', 'apps/otter/test', 'apps/otter/integration_test', 'modules/android_apps/lib', 'modules/android_apps/test', 'modules/desktop/lib', 'modules/desktop/test', 'modules/linux_apps/lib', 'modules/linux_apps/test', 'modules/monitor/lib', 'modules/monitor/test', 'modules/runtime/lib', 'modules/runtime/test', 'modules/updates/lib', 'modules/updates/test', 'modules/windows_apps/lib', 'modules/windows_apps/test', 'packages/otter_display/lib', 'packages/otter_install/lib', 'packages/otter_install/test', 'packages/otter_pictures/lib', 'packages/otter_programs/lib', 'packages/otter_programs/test')
    Invoke-OtterCheck dart @('analyze', '--fatal-infos', 'apps/otter', 'modules/android_apps', 'modules/desktop', 'modules/linux_apps', 'modules/monitor', 'modules/runtime', 'modules/updates', 'modules/windows_apps', 'packages/otter_display', 'packages/otter_install', 'packages/otter_pictures', 'packages/otter_programs')
    $failed = @()
    foreach ($member in @('packages/otter_install', 'packages/otter_programs', 'modules/android_apps', 'modules/desktop', 'modules/linux_apps', 'modules/monitor', 'modules/runtime', 'modules/updates', 'modules/windows_apps', 'apps/otter')) {
        Write-Host "Testing $member"
        Push-Location $member
        try {
            Invoke-OtterCheck flutter @('test', '--no-pub', '--timeout', '60s', '--reporter', 'expanded')
        } catch { $failed += $member } finally { Pop-Location }
    }
    if ($failed) { throw "Tests failed in: $($failed -join ', ')" }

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
