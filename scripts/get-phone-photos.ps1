# get-phone-photos.ps1
# Copies from the phone, every folder but Android, ONLY the photos taken within -Minutes of the observations listed in -Obs
# (times read from inat-pull\observations.json). Copies; never moves, renames or deletes anything on the phone.
param(
    [string[]]$Obs = @('419429111','421266314','421273147'),
    [int]$Minutes = 30,
    [string[]]$PhonePath = @('Internal storage'),
    [string]$Source = '',      # read a normal folder instead of the phone
    [switch]$NoPause
)
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Out = Join-Path $Root 'phone photos'
New-Item -ItemType Directory -Force -Path $Out | Out-Null
$inv = [Globalization.CultureInfo]::InvariantCulture
$raw = [IO.File]::ReadAllText((Join-Path $Root 'inat-pull\observations.json'.Replace('\', [IO.Path]::DirectorySeparatorChar)))
$times = @()
# read as text: the clock time as iNat gives it, which is the phone's own clock
foreach ($o in $Obs) {
    $m = [regex]::Match($raw, '"id":\s*' + $o + ',[\s\S]*?"time":\s*"(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)')
    if ($m.Success) { $times += [datetime]::ParseExact($m.Groups[1].Value, "yyyy-MM-dd'T'HH:mm:ss", $inv) } else { Write-Host "No time for observation $o" -ForegroundColor Yellow }
}
if (-not $times.Count) { Write-Host 'Nothing to look for.' -ForegroundColor Yellow; if (-not $NoPause) { $null = Read-Host 'Press Enter to close' }; exit 1 }
function Wanted([string]$name) {
    if ($name -notmatch '(20\d{6})[_-]?(\d{6}).*\.(jpe?g|heic|heif|dng)$') { return $false }
    try { $t = [datetime]::ParseExact($Matches[1] + $Matches[2], 'yyyyMMddHHmmss', $inv) } catch { return $false }
    foreach ($x in $times) { if ([math]::Abs(($t - $x).TotalMinutes) -le $Minutes) { return $true } }
    return $false
}
function Near($d) {   # a photo without the time in its name: go by the date the phone gives it
    try { $t = [datetime]$d } catch { return $false }
    foreach ($x in $times) { if ([math]::Abs(($t - $x).TotalMinutes) -le $Minutes) { return $true } }
    return $false
}
$list = New-Object System.Collections.ArrayList
function Child($folder, [string]$name) { foreach ($i in $folder.Items()) { if ($i.Name -eq $name) { return $i } }; return $null }
$got = 0; $have = 0
if ($Source) {
    foreach ($f in Get-ChildItem -LiteralPath $Source -File) {
        if (Wanted $f.Name) { if (Test-Path -LiteralPath (Join-Path $Out $f.Name)) { $have++ } else { Copy-Item -LiteralPath $f.FullName -Destination $Out; $got++ } }
    }
} else {
    $shell = New-Object -ComObject Shell.Application
    while ($true) {
        $cur = $null
        foreach ($i in $shell.NameSpace(17).Items()) { if ($i.Name -like '*S24*') { $cur = $i; break } }
        foreach ($part in $PhonePath) { if ($cur) { $cur = Child $cur.GetFolder $part } }
        if ($cur) { break }
        Write-Host "`nI can't see the phone's photos. Plug it in, unlock it, and pick 'File transfer' in its USB notification." -ForegroundColor Yellow
        if ((Read-Host 'Press Enter to try again (or type S to skip the phone)') -eq 'S') { exit 0 }
    }
    Write-Host "`nLooking through the phone's photo folders. This can take a few minutes..."
    $dest = $shell.NameSpace($Out)
    $folders = New-Object System.Collections.Queue; $folders.Enqueue($cur); $seen = 0; $span = @{}
    while ($folders.Count) {
      $dir = $folders.Dequeue(); $here = 0; $newest = ''; $dec = 0
      foreach ($i in $dir.GetFolder.Items()) {
        if ($i.IsFolder) { if ($i.Name -notlike '.*' -and $i.Name -ne 'Android') { $folders.Enqueue($i) }; continue }
        $seen++; $here++
        $fn = $null; try { $fn = [string]$i.ExtendedProperty('System.FileName') } catch { }
        if (-not $fn) { $fn = $i.Name }
        if ($fn -notmatch '\.') { $fn += '.jpg' }
        if ($fn -match '^(20\d{6})_') { $span[$Matches[1]] = 1 + [int]$span[$Matches[1]] }
        if ($fn -like '.trashed*') { continue }
        if ($fn -match '(20\d{6})[_-]?\d{6}') { if ($Matches[1] -gt $newest) { $newest = $Matches[1] }; if ($Matches[1] -like '202612*') { $dec++ } }
        $pick = Wanted $fn
        if (-not $pick -and $fn -notmatch '20\d{6}[_-]?\d{6}' -and $fn -match '\.(jpe?g|heic|heif|dng)$') { $pick = Near $i.ModifyDate }
        if (-not $pick) { continue }
        $to = Join-Path $Out $fn
        if (Test-Path -LiteralPath $to) { $have++; continue }
        $dest.CopyHere($i, 16)
        $last = -1; $same = 0
        for ($k = 0; $k -lt 240 -and $same -lt 3; $k++) {
            Start-Sleep -Milliseconds 500
            $len = if (Test-Path -LiteralPath $to) { (Get-Item -LiteralPath $to).Length } else { 0 }
            if ($len -gt 0 -and $len -eq $last) { $same++ } else { $same = 0 }
            $last = $len
        }
        if ($last -gt 0) { $got++; Write-Host "  $fn" } else { Write-Host "  $fn did not copy" -ForegroundColor Yellow }
      }
      Write-Host "  looked in $($dir.Name): $here files"
      if ($here) { $null = $list.Add("$($dir.Path -replace '^.*\\', '') | $($dir.Name) | $here files | newest $newest | $dec from December 2026") }
    }
    $days = foreach ($x in $times) { $k = $x.ToString('yyyyMMdd'); "$k`: $([int]$span[$k]) photos on the phone" }
    Set-Content -LiteralPath (Join-Path $Root 'phone-report.txt') -Value (@("$seen files seen, $got copied, $have already here") + $days + @('', 'Folders:') + @($list))
}
Write-Host "`n$got photos copied, $have already here." -ForegroundColor Green
Write-Host 'All done. Go back to the chat and say done.' -ForegroundColor Green
if (-not $NoPause) { $null = Read-Host 'Press Enter to close' }
