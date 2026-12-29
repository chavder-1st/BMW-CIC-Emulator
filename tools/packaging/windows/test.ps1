# Exercise the actual installer only inside a disposable GitHub-hosted Windows job.
param([string]$Setup, [string]$Payload, [string]$Work)
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true' -or $env:RUNNER_ENVIRONMENT -ne 'github-hosted') {
    throw 'The installation test requires a GitHub-hosted runner'
}

function Invoke-CheckedProcess([string]$File, [string]$Arguments) {
    $result = Start-Process -FilePath $File -ArgumentList $Arguments -WorkingDirectory $Work -Wait -PassThru
    if ($result.ExitCode -ne 0) { throw "$File exited with code $($result.ExitCode)" }
}

$name = 'Chavder CIC Desktop'
$app = Join-Path $env:LOCALAPPDATA "Programs\$name"
$registry = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Chavder.CIC.Desktop_is1'
$links = 'Programs', 'DesktopDirectory' | ForEach-Object { Join-Path ([Environment]::GetFolderPath($_)) "$name.lnk" }
foreach ($path in @($app, $registry) + $links) {
    if (Test-Path $path) { throw "Existing installation or shortcut at $path" }
}

$silent = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'
Invoke-CheckedProcess $Setup "$silent /TASKS=desktopicon"
try {
    if (!(Test-Path $registry)) { throw 'Setup did not register the per-user uninstaller' }
    $shell = New-Object -ComObject WScript.Shell
    foreach ($link in $links) {
        if (!(Test-Path $link) -or $shell.CreateShortcut($link).TargetPath -ne "$app\chavder-cic.exe") {
            throw "Invalid shortcut at $link"
        }
    }
    foreach ($file in Get-ChildItem $Payload -Recurse -File) {
        $dest = Join-Path $app ([IO.Path]::GetRelativePath($Payload, $file.FullName))
        if ((Get-FileHash $file.FullName).Hash -ne (Get-FileHash $dest).Hash) { throw "Invalid file $dest" }
    }
    $env:SDL_VIDEODRIVER = 'dummy'
    $env:CHAVDER_CIC_OFFLINE = '1'
    Invoke-CheckedProcess "$app\chavder-cic.exe" '--self-test'
    if (!(Test-Path "$Work/cic-frame.png")) { throw 'Missing self-test frame' }
} finally {
    Invoke-CheckedProcess "$app\unins000.exe" $silent
}
foreach ($path in @("$app\chavder-cic.exe", $registry) + $links) {
    if (Test-Path $path) { throw "Uninstall left $path behind" }
}
Write-Host 'Windows setup, both shortcuts, installed payload, offline app and uninstall passed.'
