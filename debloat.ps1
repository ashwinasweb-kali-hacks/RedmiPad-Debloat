# Redmi Pad SE debloat - phone method: per-user uninstall, restorable with install-existing.
# Usage: .\debloat.ps1 [-Serial <YOUR_ADB_SERIAL>] [-List .\debloat.txt] [-DryRun]
# Writes state\applied-<stamp>.txt (the rollback record) + state\paths-<stamp>.txt (APK paths).
param(
    [string]$Serial = '<YOUR_ADB_SERIAL>',
    [string]$List = (Join-Path $PSScriptRoot 'debloat.txt'),
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$stateDir = Join-Path $root 'state'
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

# adb writes warnings to stderr; with ErrorActionPreference=Stop that would throw.
function Invoke-Adb([string]$cmd) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & adb -s $Serial shell $cmd 2>&1
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $prev }
    return [pscustomobject]@{ Lines = @($lines | ForEach-Object { "$_".Trim() }); Code = $code }
}

# --- hard safety guard: never touch these, even if a list edit adds them ---
$forbidden = @(
    'android', 'com.android.systemui', 'com.android.shell', 'com.android.settings',
    'com.android.phone', 'com.android.providers.settings', 'com.android.providers.media',
    'com.android.providers.contacts', 'com.android.providers.telephony',
    'com.android.packageinstaller', 'com.google.android.packageinstaller',
    'com.google.android.permissioncontroller', 'com.android.permissioncontroller',
    'com.miui.home', 'com.miui.securitycenter', 'com.miui.securitycore',
    'com.google.android.gms', 'com.android.vending', 'com.google.android.gsf',
    'com.google.android.setupwizard', 'com.android.provision', 'com.android.updater',
    'com.android.location.fused', 'com.android.networkstack', 'com.google.android.networkstack',
    'com.android.server.telecom', 'com.google.android.inputmethod.latin'
)
$coreProviders = @(
    'com.android.providers.settings', 'com.android.providers.media', 'com.android.providers.contacts',
    'com.android.providers.telephony', 'com.android.providers.downloads', 'com.android.providers.calendar',
    'com.android.providers.blockednumber', 'com.android.providers.userdictionary',
    'com.google.android.providers.media.module'
)
$coreRe = '^(android|com\.android\.(systemui|shell|settings|phone|packageinstaller|updater|networkstack.*)|com\.google\.android\.(packageinstaller|permissioncontroller|gms|gsf|setupwizard|networkstack.*|inputmethod\..*)|com\.miui\.(home|securitycenter|securitycore|powerkeeper|daemon|core|rom|system))$'

$pkgs = Get-Content -LiteralPath $List |
    ForEach-Object { ($_ -replace '#.*$', '').Trim() } |
    Where-Object { $_ } |
    ForEach-Object { ($_ -split '\s+')[0] }

$bad = @($pkgs | Where-Object { $_ -notmatch '^[A-Za-z_][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$' })
if ($bad.Count) { throw "Not package names: $($bad -join ', ')" }
$blocked = @($pkgs | Where-Object { $forbidden -contains $_ -or $coreProviders -contains $_ -or $_ -cmatch $coreRe })
if ($blocked.Count) { throw "Refusing list: contains protected packages: $($blocked -join ', ')" }
if (-not $pkgs.Count) { throw "No packages in $List" }

# --- verify device ---
$model = (Invoke-Adb 'getprop ro.product.model').Lines -join ''
$sdk = (Invoke-Adb 'getprop ro.build.version.sdk').Lines -join ''
$build = (Invoke-Adb 'getprop ro.build.version.incremental').Lines -join ''
Write-Host "Device: $model (SDK $sdk, build $build), serial $Serial"

# --- backup current state before touching anything ---
$allOut = Invoke-Adb 'pm list packages'
$allOut.Lines | Out-File -Encoding utf8 (Join-Path $stateDir "all-$stamp.txt")
(Invoke-Adb 'pm list packages -d --user 0').Lines | Out-File -Encoding utf8 (Join-Path $stateDir "disabled-before-$stamp.txt")
$enabledBefore = @($allOut.Lines | ForEach-Object { if ($_ -match '^package:(\S+)') { $Matches[1] } })
$systemPkgs = @((Invoke-Adb 'pm list packages -s').Lines | ForEach-Object { if ($_ -match '^package:(\S+)') { $Matches[1] } })
$paths = @{}
foreach ($p in $pkgs) {
    $r = Invoke-Adb "pm path $p"
    $paths[$p] = (($r.Lines | Where-Object { $_ -like 'package:*' }) -join ';')
}
$paths.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" } | Set-Content -Encoding utf8 (Join-Path $stateDir "paths-$stamp.txt")

# Only system-flagged packages can be restored with install-existing.
$notSystem = @($pkgs | Where-Object { $systemPkgs -notcontains $_ })
if ($notSystem.Count) { throw "Not system-flagged (cannot rollback with install-existing): $($notSystem -join ', ')" }

$toRemove = @($pkgs | Where-Object { $enabledBefore -contains $_ })
$already = @($pkgs | Where-Object { $enabledBefore -notcontains $_ })
if ($already.Count) { Write-Host "Already absent for user 0 (skipped): $($already -join ', ')" }
if (-not $toRemove.Count) { Write-Host 'Nothing to do.'; return }

Write-Host "Will uninstall for user 0 ($($toRemove.Count) packages):"
$toRemove | ForEach-Object { Write-Host "  $_" }
if ($DryRun) { Write-Host 'Dry run - nothing changed.'; return }

# --- apply ---
$applied = New-Object System.Collections.Generic.List[string]
$failed = New-Object System.Collections.Generic.List[string]
foreach ($p in $toRemove) {
    $r = Invoke-Adb "pm uninstall --user 0 $p"
    if (($r.Lines -join ' ') -match '^Success' ) {
        $applied.Add($p)
        Write-Host "  removed   $p"
    } else {
        $failed.Add($p)
        Write-Host "  FAILED    $p -> $($r.Lines -join ' | ')"
    }
}

# --- record what we actually changed (this is what restore.ps1 replays) ---
$record = Join-Path $stateDir "applied-$stamp.txt"
$applied | Set-Content -Encoding utf8 $record
Write-Host "Record written: $record"

# --- read back from the device, don't trust pm's output ---
$enabledNow = @((Invoke-Adb 'pm list packages -e --user 0').Lines | ForEach-Object { if ($_ -match '^package:(\S+)') { $Matches[1] } })
$stillOn = @($applied | Where-Object { $enabledNow -contains $_ })
if ($stillOn.Count) { Write-Warning "Still installed for user 0: $($stillOn -join ', ')" }

Write-Host ''
Write-Host "Removed: $($applied.Count)  Failed: $($failed.Count)  Still present: $($stillOn.Count)"
Write-Host "Rollback: .\restore.ps1 -Serial $Serial -Record $record"
if ($failed.Count) { exit 1 }

