# Copies every file from the iPhone (Internal Storage\DCIM folders) into a NEW folder, one file at a time.
# - Never touches the phone except to read.
# - Never touches the old backup folder.
# - Safe to stop and re-run: files already copied with the right size are skipped.
# - A leftover partial file (wrong size) in the NEW folder is replaced.
param(
    [string]$Dest = 'D:\backups\iphone photo copy\jh-full',
    [string[]]$Only = @(),          # optional: only these phone folder names (for testing)
    [int]$Retries = 3,
    [string]$SkipFile = 'skip-list.txt'   # file names listed here (one per line) are not copied; handle by hand
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$log = Join-Path $here 'copy-log.txt'
$failLog = Join-Path $here 'copy-failed.csv'
function Say($m) { $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m"; Write-Host $line; Add-Content -LiteralPath $log -Value $line }

$shell = New-Object -ComObject Shell.Application

# Keep the PC awake while this script runs (released automatically when it exits).
Add-Type -Namespace Win -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);'
[void][Win.Power]::SetThreadExecutionState([uint32]'0x80000001')  # ES_CONTINUOUS | ES_SYSTEM_REQUIRED

function Get-PhoneRoot {
    for ($i = 0; $i -lt 60; $i++) {
        try {
            $phone = $shell.NameSpace(17).Items() | Where-Object { $_.Name -match 'iPhone|Apple' } | Select-Object -First 1
            if ($phone) {
                $storage = $phone.GetFolder.Items() | Select-Object -First 1
                if ($storage) {
                    $dcim = $storage.GetFolder.Items() | Where-Object { $_.Name -eq 'DCIM' } | Select-Object -First 1
                    if ($dcim) { return $dcim.GetFolder } else { return $storage.GetFolder }
                }
            }
        } catch {}
        if ($i -eq 0) { Say 'Cannot see the phone. Plug it in and unlock it. Waiting...' }
        Start-Sleep -Seconds 10
    }
    throw 'Phone not found after 10 minutes.'
}

function Get-PhoneSize($it) {
    $s = $it.ExtendedProperty('System.Size'); if ($null -eq $s) { $s = $it.Size }; return [int64]$s
}

New-Item -ItemType Directory -Force -Path $Dest | Out-Null
Say "=== Copy started. Dest: $Dest ==="
$root = Get-PhoneRoot
$folders = @($root.Items() | Where-Object { $_.IsFolder } | Sort-Object Name)
$Only = @($Only | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if ($Only.Count) { $folders = @($folders | Where-Object { $Only -contains $_.Name }) }
Say "Phone folders to process: $($folders.Count)"

# Index everything already in Dest by name+size, so files are skipped even if the phone renames its folders after a reconnect.
$have = @{}
Get-ChildItem -LiteralPath $Dest -File -Recurse | ForEach-Object { $have["$($_.Name)|$($_.Length)".ToLower()] = 1 }
Say "Already in destination: $($have.Count) files"

$skipPath = Join-Path $here $SkipFile
$skipNames = @{}
if (Test-Path -LiteralPath $skipPath) { Get-Content -LiteralPath $skipPath | Where-Object { $_.Trim() } | ForEach-Object { $skipNames[$_.Trim().ToLower()] = 1 } }
if ($skipNames.Count) { Say "Skip list: $($skipNames.Keys -join ', ')" }

$tot = @{ copied = 0; skipped = 0; failed = 0; bytes = 0; skiplist = 0 }
$start = Get-Date
$fi = 0
foreach ($pf in $folders) {
    $fi++
    $destDir = Join-Path $Dest $pf.Name
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    $destShell = $shell.NameSpace($destDir)
    $items = @($pf.GetFolder.Items() | Where-Object { -not $_.IsFolder })
    Say ("[{0}/{1}] {2}: {3} files" -f $fi, $folders.Count, $pf.Name, $items.Count)
    # Phone folders are never really empty. Several empty in a row = the phone link is broken.
    if ($items.Count -eq 0) { $emptyRun++ } else { $emptyRun = 0 }
    if ($emptyRun -ge 3) { Say 'STOPPED: phone shows empty folders, so the connection is broken. Unplug, restart the iPhone, plug in unlocked, then run again.'; exit 2 }

    foreach ($it in $items) {
        $name = $it.Name
        $want = Get-PhoneSize $it
        $target = Join-Path $destDir $name
        if ($have["$name|$want".ToLower()]) { $tot.skipped++; continue }
        if ($skipNames[$name.ToLower()]) { $tot.skiplist++; Say "  on skip list, not copied: $($pf.Name)\$name"; continue }

        $ok = $false
        for ($try = 1; $try -le $Retries -and -not $ok; $try++) {
            if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }  # partial file from an earlier run of THIS script
            try { $destShell.CopyHere($it, 4 + 16 + 512 + 1024) } catch { Say "  copy call error on $name : $($_.Exception.Message)" }
            # wait for the file to arrive at full size
            $limit = (Get-Date).AddSeconds(60 + [math]::Ceiling($want / 1MB) * 2)
            $last = -1; $stableSince = Get-Date
            while ((Get-Date) -lt $limit) {
                Start-Sleep -Milliseconds 200
                if (Test-Path -LiteralPath $target) {
                    $len = (Get-Item -LiteralPath $target).Length
                    if ($len -eq $want) { $ok = $true; break }
                    if ($len -ne $last) { $last = $len; $stableSince = Get-Date }
                }
            }
            if (-not $ok) { Say "  retry $try failed: $name (want $want, got $last)" }
        }
        if ($ok) { $tot.copied++; $tot.bytes += $want; $have["$name|$want".ToLower()] = 1 }
        else {
            $tot.failed++
            if (-not (Test-Path -LiteralPath $failLog)) { Set-Content -LiteralPath $failLog -Value 'Folder,Name,PhoneSize' }
            Add-Content -LiteralPath $failLog -Value "$($pf.Name),$name,$want"
        }
        if (($tot.copied + $tot.failed) % 100 -eq 0 -and $tot.copied -gt 0) {
            $mins = ((Get-Date) - $start).TotalMinutes
            Say ("  progress: copied {0} ({1:n1} GB), skipped {2}, failed {3}, {4:n1} MB/s" -f $tot.copied, ($tot.bytes / 1GB), $tot.skipped, $tot.failed, ($tot.bytes / 1MB / [math]::Max($mins * 60, 1)))
        }
    }
}
$mins = ((Get-Date) - $start).TotalMinutes
Say ("=== DONE in {0:n0} min. copied {1} ({2:n1} GB), skipped {3}, failed {4} ===" -f $mins, $tot.copied, ($tot.bytes / 1GB), $tot.skipped, $tot.failed)
if ($tot.failed) { Say "Failed files listed in $failLog. Re-run this script to retry them." }
