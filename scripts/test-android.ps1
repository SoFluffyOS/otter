# Run the Flutter integration test on an authorized test device. The test
# replaces dev.sofluffy.otter temporarily and uses memory for its writes.
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Device
)
$ErrorActionPreference = 'Stop'

function Invoke-OtterAndroidTool([string]$Tool, [string[]]$Arguments) {
    # Windows PowerShell redirects native warnings to the error stream.
    $ErrorActionPreference = 'Continue'
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) {
        $command = if ($Tool -eq 'adb') { $Arguments[2..3] } else { $Arguments[0] }
        throw "$Tool $command failed with exit code $LASTEXITCODE"
    }
}

function Invoke-OtterAdb([string[]]$Arguments) {
    Invoke-OtterAndroidTool adb (@('-s', $Device) + $Arguments)
}

function Start-OtterApk([string]$Path) {
    Invoke-OtterAdb @('install', '-r', $Path)
    # The old activity can still be shutting down when install returns.
    Start-Sleep -Seconds 2
    $result = Invoke-OtterAdb @('shell', 'am', 'start', '-W', '-n', 'dev.sofluffy.otter/.MainActivity')
    if (-not ($result -match '^Status: ok')) {
        throw "Otter did not start. $result"
    }
}

Push-Location (Join-Path $PSScriptRoot '../apps/otter')
try {
    $abi = Invoke-OtterAdb @('shell', 'getprop', 'ro.product.cpu.abi')
    $target = switch ($abi) {
        'arm64-v8a' { 'android-arm64' }
        'armeabi-v7a' { 'android-arm' }
        'x86_64' { 'android-x64' }
        default { throw "Unsupported Android ABI $abi" }
    }
    $out = 'build/app/outputs/flutter-apk'
    $testApk = "build/otter-device-test-$([guid]::NewGuid()).apk"
    $build = @('build', 'apk', '--target-platform', $target)
    Invoke-OtterAndroidTool flutter ($build + '--release')
    Invoke-OtterAndroidTool flutter ($build + @('--debug', '--target', 'integration_test/desktop_test.dart'))
    Copy-Item -LiteralPath "$out/app-debug.apk" -Destination $testApk
    try {
        # Put the normal entry point back in app-debug.apk before installing.
        Invoke-OtterAndroidTool flutter @('build', 'apk', '--debug')
        try {
            Start-OtterApk $testApk
            $appPid = $null
            for ($attempt = 0; $attempt -lt 10; $attempt++) {
                $appPid = & adb -s $Device shell pidof dev.sofluffy.otter
                if ($appPid) { break }
                Start-Sleep -Milliseconds 500
            }
            if ($appPid -notmatch '^[0-9]+$') { throw 'Could not identify the Otter process.' }

            # Running on-device avoids a VM service connection over USB.
            $deadline = (Get-Date).AddSeconds(120)
            do {
                Start-Sleep -Seconds 2
                $lines = Invoke-OtterAdb @('logcat', "--pid=$appPid", '-d', '-s', 'flutter:I', 'AndroidRuntime:E')
                if ($lines -match 'Some tests failed|Unhandled Exception|FATAL EXCEPTION') {
                    $lines | Where-Object { $_ -notmatch 'https?://' } | Select-Object -Last 40 | Write-Host
                    throw 'The Android test failed.'
                }
                if ($lines -match '\+[1-9][0-9]*: All tests passed!') {
                    $lines | Select-String -Pattern ' [0-9]+:[0-9]+ \+' | ForEach-Object { Write-Host $_.Line }
                    return
                }
            } while ((Get-Date) -lt $deadline)
            throw 'No Android test result within two minutes.'
        } finally {
            Write-Host 'Installing the regular preview and retaining app data.'
            Start-OtterApk "$out/app-release.apk"
        }
    } finally {
        Remove-Item -LiteralPath $testApk -Force -ErrorAction SilentlyContinue
    }
} finally { Pop-Location }
