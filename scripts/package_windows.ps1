# Builds the Windows zip for a GitHub release, on Windows:
#
#   build/windows-packages/Otter-<version>-windows-<x64|arm64>.zip
#   build/windows-packages/SHA256SUMS
#
# It unpacks to one folder. Run otter.exe in it.
$ErrorActionPreference = 'Stop'

function Invoke-OtterBuild([string[]]$Arguments) {
    # Windows PowerShell may redirect a native warning to its error stream.
    $ErrorActionPreference = 'Continue'
    & flutter @Arguments
    if ($LASTEXITCODE -ne 0) { throw "flutter $Arguments failed" }
}

$arch = switch ($env:PROCESSOR_ARCHITECTURE) {
    'AMD64' { 'x64' }
    'ARM64' { 'arm64' }
    default { throw "Unsupported machine: $env:PROCESSOR_ARCHITECTURE" }
}

Push-Location (Join-Path $PSScriptRoot '..')
try {
    $match = Select-String -LiteralPath 'apps/otter/pubspec.yaml' -Pattern '^version:\s*([^+\s]+)'
    if (-not $match) { throw 'No version in apps/otter/pubspec.yaml' }
    $name = "Otter-$($match.Matches[0].Groups[1].Value)-windows-$arch"

    Invoke-OtterBuild @('pub', 'get', '--enforce-lockfile')
    Push-Location apps/otter
    try { Invoke-OtterBuild @('build', 'windows', '--release') } finally { Pop-Location }

    $out = Join-Path (Get-Location) 'build/windows-packages'
    New-Item -ItemType Directory -Path $out -Force | Out-Null
    Get-ChildItem -LiteralPath $out -File | Where-Object Name -Match '^(Otter-.*\.zip|SHA256SUMS)$' | Remove-Item

    $temporary = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
    $stage = Join-Path $temporary $name
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    try {
        Copy-Item -Path "apps/otter/build/windows/$arch/runner/Release/*" -Destination $stage -Recurse
        Copy-Item -LiteralPath 'LICENSE' -Destination (Join-Path $stage 'LICENSE.txt')

        # A new Windows doesn't have the Visual C++ runtime, and without it
        # otter.exe ends before it shows anything.
        foreach ($library in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
            $source = Join-Path $env:SystemRoot "System32/$library"
            if (Test-Path -LiteralPath $source) {
                Copy-Item -LiteralPath $source -Destination $stage
            } elseif ($library -ne 'vcruntime140_1.dll' -or $arch -eq 'x64') {
                throw "$library is missing. Install the Visual C++ runtime first."
            }
        }

        $zip = Join-Path $out "$name.zip"
        Compress-Archive -Path $stage -DestinationPath $zip
        $sum = (Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLowerInvariant()
        [IO.File]::WriteAllText((Join-Path $out 'SHA256SUMS'), "$sum  $name.zip`n")
        Write-Host "$sum  $name.zip"
    } finally {
        Remove-Item -LiteralPath $temporary -Recurse -Force
    }
} finally {
    Pop-Location
}
