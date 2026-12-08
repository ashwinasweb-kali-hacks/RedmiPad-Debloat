# Undo redmipad-debloat\debloat.ps1: restore the packages that were uninstalled for user 0.
# Usage: .\restore.ps1 [-Serial <YOUR_ADB_SERIAL>] [-Record .\state\applied-<stamp>.txt]
# Without -Record it uses the newest record in .\state\.
param(
    [string]$Serial = '<YOUR_ADB_SERIAL>',
    [string]$Record
)
$ErrorActionPreference = 'Stop'
$stateDir = Join-Path $PSScriptRoot 'state'
if (-not $Record) {
    $Record = Get-ChildItem $stateDir -Filter 'applied-*.txt' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $Record -or -not (Test-Path -LiteralPath $Record)) { throw 'No applied-*.txt record found. Pass -Record explicitly.' }

function Invoke-Adb([string]$cmd) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & adb -s $Serial shell $cmd 2>&1
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    return [pscustomobject]@{ Lines = @($lines | ForEach-Object { "$_".Trim() }); Code = $code }
}

$pkgs = @(Get-Content -LiteralPath $Record | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if (-not $pkgs.Count) { Write-Host "Record $Record is empty - nothing to restore."; return }
Write-Host "Restoring $($pkgs.Count) packages from $Record"

$failed = New-Object System.Collections.Generic.List[string]
foreach ($p in $pkgs) {
    $r = Invoke-Adb "cmd package install-existing --user 0 $p"
    if (($r.Lines -join ' ') -match 'installed for user') {
        Write-Host "  restored  $p"
    } else {
        $failed.Add($p)
        Write-Host "  FAILED    $p -> $($r.Lines -join ' | ')"
    }
}

$enabledNow = @((Invoke-Adb 'pm list packages -e --user 0').Lines | ForEach-Object { if ($_ -match '^package:(\S+)') { $Matches[1] } })
$stillOff = @($pkgs | Where-Object { $enabledNow -notcontains $_ })
if ($stillOff.Count) { Write-Warning "Still missing for user 0: $($stillOff -join ', ')" }
Write-Host ''
Write-Host "Restored: $($pkgs.Count - $stillOff.Count)  Still missing: $($stillOff.Count)"
if ($failed.Count -or $stillOff.Count) { exit 1 }

