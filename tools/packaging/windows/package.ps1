# Run in PowerShell 7 from the repository root after building the x64 Release target.
# Requires Visual Studio with its redistributable runtime, vcpkg and Inno Setup 6.
$ErrorActionPreference = 'Stop'
$build = (Resolve-Path 'build/desktop').Path
$dist = (New-Item -ItemType Directory -Force 'dist').FullName
$stage = Join-Path $build ([guid]::NewGuid().ToString())
$payload = Join-Path $stage 'payload'
$version = (Select-String -Path "$build/CMakeCache.txt" -Pattern '^CMAKE_PROJECT_VERSION:STATIC=(\d+\.\d+\.\d+)$').Matches[0].Groups[1].Value
if (!$version) { throw 'Missing CMake project version' }

$programs = ${env:ProgramFiles(x86)}
$compiler = "$programs\Inno Setup 6\ISCC.exe"
if (!(Test-Path $compiler)) { $compiler = (Get-Command ISCC.exe).Source }
$vs = & "$programs\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Redist.14.Latest -property installationPath
if (!$vs) { throw 'Missing Visual Studio C++ runtime redistributables' }

# Only take the required app-local CRT files from the x64 Release redistribution directory.
$crt = Get-ChildItem "$vs\VC\Redist\MSVC" -Directory |
    Where-Object { $_.Name -match '^14\.\d+\.\d+$' } |
    Sort-Object { [version]$_.Name } -Descending |
    ForEach-Object { Get-ChildItem (Join-Path $_.FullName 'x64/Microsoft.VC*.CRT') -Directory } |
    Where-Object { $_.Name -match '^Microsoft\.VC14[0-9]\.CRT$' } |
    Select-Object -First 1 -ExpandProperty FullName
if (!$crt) { throw 'Missing x64 Microsoft Visual C++ 14 runtime' }
Write-Host "Using app-local runtime from $crt"
$vcpkg = "$env:VCPKG_INSTALLATION_ROOT\installed\x64-windows"
$runtime = 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll'
try {
    New-Item -ItemType Directory -Path "$payload/licenses" -Force | Out-Null
    Copy-Item "$build/Release/chavder-cic.exe", 'docs/INSTALL.md', 'docs/DESKTOP.md', 'docs/UPDATES.md',
        'docs/PORTABLE-LAB.md', 'SECURITY.md', 'THIRD_PARTY_NOTICES.md', 'tools/run_lab.py', 'tools/Start-CIC.cmd' $payload
    foreach ($dll in Get-ChildItem "$build/Release/*.dll" -File) {
        # Reject any stale or unrelated build output.
        if ((Get-FileHash $dll.FullName).Hash -ne (Get-FileHash "$vcpkg/bin/$($dll.Name)").Hash) {
            throw "Unexpected runtime $($dll.Name)"
        }
        Copy-Item $dll.FullName $payload
    }
    foreach ($name in $runtime) { Copy-Item (Join-Path $crt $name) $payload }
    Get-ChildItem "$vcpkg/share/*/copyright" | ForEach-Object {
        Copy-Item $_.FullName "$payload/licenses/$($_.Directory.Name).txt"
    }
    foreach ($name in 'sdl2', 'curl', 'json-c', 'freetype', 'libpng') {
        if (!(Test-Path "$payload/licenses/$name.txt")) { throw "Missing $name notice" }
    }
    Copy-Item "$PSScriptRoot/setup.iss", "$build/chavder-cic.ico" $stage
    & $compiler /Q "/DAppVersion=$version" "/O$dist" "$stage/setup.iss"
    if ($LASTEXITCODE -ne 0) { throw 'Setup compilation failed' }
    $setup = (Get-Item "$dist/Chavder-CIC-Setup.exe").FullName
    Write-Host "Built $setup for version $version"

    if ($env:GITHUB_ACTIONS -eq 'true' -and $env:RUNNER_ENVIRONMENT -eq 'github-hosted') {
        & "$PSScriptRoot/test.ps1" -Setup $setup -Payload $payload -Work $stage
    }
} finally {
    if (Test-Path $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
}
