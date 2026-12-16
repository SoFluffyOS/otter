param([switch]$BuildApk,[switch]$Shared)
$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
    if ($Shared) { & ./packages/fluffy_desktop/scripts/check.ps1 -BuildWeb }
    flutter pub get
    if ($LASTEXITCODE) { throw 'Resolution failed' }
    dart format --output=none --set-exit-if-changed apps/otter/lib apps/otter/test
    if ($LASTEXITCODE) { throw 'Formatting failed' }
    dart analyze --fatal-infos apps/otter
    if ($LASTEXITCODE) { throw 'Analysis failed' }
    Set-Location apps/otter
    flutter test --no-pub --reporter expanded
    if ($LASTEXITCODE) { throw 'Tests failed' }
    if ($BuildApk) {
        flutter build apk --debug --no-pub
        if ($LASTEXITCODE) { throw 'APK build failed' }
    }
} finally { Pop-Location }
