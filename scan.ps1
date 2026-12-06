# READ-ONLY scan: compares iPhone DCIM folders to a local backup folder.
# Copies nothing. Writes nothing to the phone or the backup folder.
param(
    [string]$Local = 'D:\backups\iphone photo copy\jh',
    [string]$OutDir = $PSScriptRoot
)

$ErrorActionPreference = 'Stop'
$log = Join-Path $OutDir 'scan-log.txt'
function Say($m) { $line = "$(Get-Date -Format 'HH:mm:ss') $m"; Write-Host $line; Add-Content -LiteralPath $log -Value $line }
Set-Content -LiteralPath $log -Value ''

$shell = New-Object -ComObject Shell.Application
$pc = $shell.NameSpace(17)  # This PC
$phone = $pc.Items() | Where-Object { $_.Name -match 'iPhone|Apple' } | Select-Object -First 1
if (-not $phone) { Say 'PHONE NOT FOUND. Plug in, unlock, tap Trust.'; exit 1 }
Say "Phone: $($phone.Name)"

$storage = $phone.GetFolder.Items() | Select-Object -First 1
if (-not $storage) { Say 'Phone storage not visible. Unlock the phone and try again.'; exit 1 }
$dcim = $storage.GetFolder.Items() | Where-Object { $_.Name -eq 'DCIM' } | Select-Object -First 1
$root = if ($dcim) { $dcim.GetFolder } else { $storage.GetFolder }
Say "Root: $($storage.Name)$(if($dcim){'\DCIM'})"

$rows = New-Object System.Collections.Generic.List[object]
$phoneFolders = @($root.Items() | Where-Object { $_.IsFolder })
Say "Phone folders: $($phoneFolders.Count)"

foreach ($pf in $phoneFolders) {
    $t = Get-Date
    $items = @($pf.GetFolder.Items() | Where-Object { -not $_.IsFolder })
    foreach ($it in $items) {
        $size = $it.ExtendedProperty('System.Size')
        if ($null -eq $size) { $size = $it.Size }
        $rows.Add([pscustomobject]@{ Folder = $pf.Name; Name = $it.Name; PhoneSize = [int64]$size })
    }
    Say ("  {0,-10} {1,6} files  ({2:n0}s)" -f $pf.Name, $items.Count, ((Get-Date) - $t).TotalSeconds)
}

# Local side
$localFiles = @{}
$localByBase = @{}
Get-ChildItem -LiteralPath $Local -File -Recurse | ForEach-Object {
    $folder = Split-Path (Split-Path $_.FullName -Parent) -Leaf
    $localFiles["$folder\$($_.Name)".ToLower()] = $_
    $localByBase["$folder\$([IO.Path]::GetFileNameWithoutExtension($_.Name))".ToLower()] = $_
}

$result = New-Object System.Collections.Generic.List[object]
$seen = @{}
foreach ($r in $rows) {
    $key = "$($r.Folder)\$($r.Name)".ToLower()
    $lf = $localFiles[$key]
    $status =
        if ($lf) {
            $seen[$key] = 1
            if ($lf.Length -eq $r.PhoneSize -or $r.PhoneSize -le 0) { 'both-match' }
            elseif ($lf.Length -lt $r.PhoneSize) { 'both-local-smaller' }
            else { 'both-local-bigger' }
        } else {
            $bk = "$($r.Folder)\$([IO.Path]::GetFileNameWithoutExtension($r.Name))".ToLower()
            $alt = $localByBase[$bk]
            if ($alt) { $seen["$($r.Folder)\$($alt.Name)".ToLower()] = 1; "both-diff-format($($alt.Extension))" }
            else { 'phone-only' }
        }
    $result.Add([pscustomobject]@{ Status = $status; Folder = $r.Folder; Name = $r.Name; PhoneSize = $r.PhoneSize; LocalSize = if ($lf) { $lf.Length } else { $null } })
}
foreach ($k in $localFiles.Keys) {
    if (-not $seen[$k]) {
        $f = $localFiles[$k]
        $result.Add([pscustomobject]@{ Status = 'local-only'; Folder = (Split-Path $k -Parent); Name = $f.Name; PhoneSize = $null; LocalSize = $f.Length })
    }
}

$csv = Join-Path $OutDir 'scan-report.csv'
$result | Sort-Object Folder, Name | Export-Csv -LiteralPath $csv -NoTypeInformation

Say ''
Say '=== TOTALS ==='
$result | Group-Object Status | Sort-Object Name | ForEach-Object { Say ("{0,-28} {1,7}" -f $_.Name, $_.Count) }
Say ''
Say '=== BY FOLDER ==='
$result | Group-Object Folder | Sort-Object Name | ForEach-Object {
    $g = $_.Group | Group-Object Status
    $c = @{}; $g | ForEach-Object { $c[$_.Name] = $_.Count }
    $diff = ($g | Where-Object { $_.Name -like 'both-diff*' } | Measure-Object Count -Sum).Sum
    Say ("{0,-10} match {1,5} | phone-only {2,5} | local-only {3,5} | cut-off {4,4} | other-format {5,4}" -f $_.Name, [int]$c['both-match'], [int]$c['phone-only'], [int]$c['local-only'], [int]$c['both-local-smaller'], [int]$diff)
}
Say "Report: $csv"
