# update-inat-notes.ps1
# Bulk-updates the notes (description) on your iNaturalist observations through the iNaturalist API.
#
#   -Step Pull      (default) read-only, no login. Saves the current notes and iNat's photo copies to inat-pull.zip.
#   -Step Preview   read-only, no login. Shows old and new text for every observation in inat-notes.json.
#   -Step Apply     asks for your API token, changes ONE observation, waits for you to look at it, then does the rest.
#   -Step Undo      puts back the notes saved in a backup file: -Step Undo -Backup "inat-notes-backup-....json"
#
# Only the notes are changed, plus the date and pin of an entry that has "set" in inat-notes.json:
#   "set": {"latitude": 45.58144, "longitude": -94.39454, "observed_on_string": "2026-11-03 14:48:26"}
# Photos and IDs are never sent, every request tells iNat to leave the photos alone (ignore_photos), and the photo list is checked after each change; any difference stops the run.
# An observation edited since inat-notes.json was written is skipped, never overwritten.
#
# Token: sign in at inaturalist.org, copy everything on https://www.inaturalist.org/users/api_token
# The script reads it from the clipboard, then clears the clipboard. It is never saved, and expires after 24 hours.
param(
    [ValidateSet('Pull','Preview','Apply','Undo')][string]$Step = 'Pull',
    [string[]]$Obs = @('403371636','403973288','403397836','403980005','403981218','403983794','417311126','419429111','421266314','421273147'),
    [string[]]$Book = @(   # the book's visits: notes only, to copy their link format
    '404201726','404201388','407926539','413378217','413400285','413400017','412858244','413245827',
    '404568078','406258913','405318852','405319324','406190268','406652375','411205118','411412958',
    '411772058','404863900','406439107','407929200','404864120','406439825','407930375','403994561',
    '403994840','407931877','407834792','404863558','406441839','406442095','406442311','406451182',
    '406442454','408967118','403997319','407920498','407920767','407921838','407925409','407922832',
    '407919587','408396413','411204946','410012355','405789023','406200623'),
    [string]$NotesFile = 'inat-notes.json',
    [string]$Backup = '',
    [string]$Login = 'ieatfrogsandbugsanddirt',
    [string]$Api = 'https://api.inaturalist.org/v1',
    [string]$PhotoBase = 'https://inaturalist-open-data.s3.amazonaws.com/photos',
    [double]$DelaySec = 1.5,
    [switch]$NoPause
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Utf8 = New-Object Text.UTF8Encoding $false
$Agent = 'fall-flush-saint-johns-arboretum notes updater'
function Pause-End { if (-not $NoPause) { $null = Read-Host 'Press Enter to close' } }
function Stop-WithMessage([string]$m) { Write-Host "`n$m" -ForegroundColor Yellow; Pause-End; exit 1 }
function In-Root([string]$p) { if ([IO.Path]::IsPathRooted($p)) { $p } else { Join-Path $Root $p } }
function Norm([string]$t) { return ($t -replace "`r`n", "`n").Trim() }
function New-Client([string]$token) {
    $w = New-Object Net.WebClient; $w.Encoding = $Utf8
    $w.Headers['User-Agent'] = $Agent; $w.Headers['Accept'] = 'application/json'
    if ($token) { $w.Headers['Authorization'] = $token }
    return $w
}
function Get-Obs([string[]]$ids, [string]$token) {
    $all = @()
    for ($k = 0; $k -lt $ids.Count; $k += 25) {
        $part = @($ids[$k..([math]::Min($k + 24, $ids.Count - 1))])
        $r = (New-Client $token).DownloadString("$Api/observations/$($part -join ',')") | ConvertFrom-Json
        $all += @($r.results)
        if ($k + 25 -lt $ids.Count) { Start-Sleep -Milliseconds ([int]($DelaySec * 1000)) }
    }
    return $all
}
function Pin-Done($o, $s) {   # does the observation already have the date and pin in "set"?
    if (-not $s) { return $true }
    $at = ([string]$o.location).Split(',')
    if ($at.Count -ne 2) { return $false }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    return ([math]::Abs([double]::Parse($at[0], $inv) - [double]$s.latitude) -lt 0.00002) -and
           ([math]::Abs([double]::Parse($at[1], $inv) - [double]$s.longitude) -lt 0.00002) -and
           ($o.observed_on_details.date -and ([datetime]$o.observed_on_details.date).ToString('yyyy-MM-dd') -eq ([string]$s.observed_on_string).Substring(0, 10))
}
function Pin-Now($o) {
    $at = ([string]$o.location).Split(','); $inv = [Globalization.CultureInfo]::InvariantCulture
    return [pscustomobject]@{ latitude = [double]::Parse($at[0], $inv); longitude = [double]::Parse($at[1], $inv); observed_on_string = [string]$o.observed_on_string }
}
function Photo-Ids($o) { return (@($o.observation_photos | ForEach-Object { [string]$_.photo.id }) | Sort-Object) -join ' ' }
function Read-Notes([string]$file) {
    $p = In-Root $file
    if (-not (Test-Path -LiteralPath $p)) { Stop-WithMessage "Can't find $p" }
    $parsed = [IO.File]::ReadAllText($p, $Utf8) | ConvertFrom-Json
    return @($parsed | ForEach-Object { $_ })
}

if ($Step -eq 'Pull') {
    $dir = Join-Path $Root 'inat-pull'; New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $found = @(Get-Obs @(@($Obs) + @($Book) | Select-Object -Unique) '')
    $out = @()
    foreach ($o in $found) {
        $ph = @($o.observation_photos | Sort-Object position | ForEach-Object { [string]$_.photo.id })
        $out += [pscustomobject]@{
            id = $o.id; observer = $o.user.login; time = $o.time_observed_at; location = $o.location; grade = $o.quality_grade
            taxon = $o.taxon.name; common = $o.taxon.preferred_common_name; description = $o.description; photos = $ph
            ids = @($o.identifications | ForEach-Object { "$($_.user.login): $($_.taxon.name) (current: $($_.current)) $($_.body)" })
            fields = @($o.ofvs | ForEach-Object { "$($_.name) = $($_.value)" })
        }
        Write-Host ("{0}  {1}  {2}  {3} photos" -f $o.id, $o.time_observed_at, $o.taxon.name, $ph.Count)
        if ($Obs -notcontains [string]$o.id) { continue }
        $k = 0
        foreach ($p in $ph) {
            $k++; $f = Join-Path $dir ('{0}_{1:D2}_{2}.jpg' -f $o.id, $k, $p)
            if (-not (Test-Path -LiteralPath $f)) {
                try { (New-Client '').DownloadFile("$PhotoBase/$p/original.jpg", $f) }
                catch { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f }; Write-Host "  photo $p didn't download: $($_.Exception.Message)" -ForegroundColor Yellow }
            }
        }
    }
    [IO.File]::WriteAllText((Join-Path $dir 'observations.json'), (ConvertTo-Json -InputObject @($out) -Depth 6), $Utf8)
    $miss = @(@($Obs) + @($Book) | Where-Object { @($found | ForEach-Object { [string]$_.id }) -notcontains $_ })
    if ($miss.Count) { Write-Host "Not returned by iNat: $($miss -join ', ')" -ForegroundColor Yellow }
    $zip = Join-Path $Root 'inat-pull.zip'
    Compress-Archive -Path (Join-Path $dir '*') -DestinationPath $zip -Force
    Write-Host "`nRead back $($found.Count) observations." -ForegroundColor Green
    if (-not $NoPause) { Write-Host 'Go back to the chat and say done.' -ForegroundColor Green }
    Pause-End; exit 0
}

# ------------------------------------------------------------ what to change
if ($Step -eq 'Undo') {
    if (-not $Backup) { Stop-WithMessage 'Say which backup: -Step Undo -Backup "inat-notes-backup-....json"' }
    $want = @(Read-Notes $Backup | ForEach-Object { [pscustomobject]@{ id = [string]$_.id; old = $_.new; new = $_.old; set = $_.oldset } })
} else {
    $want = @(Read-Notes $NotesFile | ForEach-Object { [pscustomobject]@{ id = [string]$_.id; old = $_.old; new = $_.new; set = $_.set } })
}
if (-not $want.Count) { Stop-WithMessage 'No notes to change.' }
$live = @{}; foreach ($o in (Get-Obs @($want.id) '')) { $live[[string]$o.id] = $o }
$todo = @()
foreach ($w in $want) {
    $o = $live[$w.id]
    Write-Host "`n==== $($w.id)" -ForegroundColor Cyan
    if (-not $o) { Write-Host 'skipped: iNat did not return it' -ForegroundColor Yellow; continue }
    if ($o.user.login -ne $Login) { Write-Host 'skipped: not your observation' -ForegroundColor Yellow; continue }
    $noteDone = (Norm $o.description) -eq (Norm $w.new)
    if ($noteDone -and (Pin-Done $o $w.set)) { Write-Host 'already done'; continue }
    if (-not $noteDone -and @($w.old | Where-Object { (Norm $o.description) -eq (Norm $_) }).Count -eq 0) {   # old may list several versions
        Write-Host 'skipped: its notes on iNat have changed since this file was written' -ForegroundColor Yellow; continue }
    Write-Host "$($o.taxon.name), $($o.observed_on)"
    Write-Host '--- now'; Write-Host $o.description -ForegroundColor DarkGray
    Write-Host '--- will become'; Write-Host $w.new -ForegroundColor Green
    if ($w.set -and -not (Pin-Done $o $w.set)) { Write-Host "--- date and pin: $($o.observed_on_string) at $($o.location)  ->  $($w.set.observed_on_string) at $($w.set.latitude),$($w.set.longitude)" -ForegroundColor Magenta }
    $todo += $w
}
Write-Host "`n$($todo.Count) of $($want.Count) to change."
# photos to add: inat-photos.json, [{"id": "403981218", "file": "far shot.jpg"}]; each is added once (inat-photos-added.txt)
$added = Join-Path $Root 'inat-photos-added.txt'
$doneP = @(if (Test-Path -LiteralPath $added) { Get-Content -LiteralPath $added })
$addP = @()
if ($Step -ne 'Undo' -and (Test-Path -LiteralPath (Join-Path $Root 'inat-photos.json'))) {
    $addP = @(Read-Notes 'inat-photos.json' | Where-Object { $doneP -notcontains "$($_.id) $($_.file)" })
    foreach ($a in $addP) {
        if (-not (Test-Path -LiteralPath (In-Root $a.file))) { Stop-WithMessage "Can't find the photo $($a.file)" }
        Write-Host "Photo to add: $($a.file)  ->  https://www.inaturalist.org/observations/$($a.id)" -ForegroundColor Magenta
    }
}
if ($Step -eq 'Preview' -or (-not $todo.Count -and -not $addP.Count)) { Write-Host 'Nothing on iNat was changed.'; Pause-End; exit 0 }

# ------------------------------------------------------------ log in, back up, change one, look, change the rest
$page = 'https://www.inaturalist.org/users/api_token'
Write-Host "`nOpening your token page: $page"
if ($Api -like 'https://api.inaturalist.org/*') { try { Start-Process $page } catch { Write-Host 'It did not open by itself; open that address in your browser.' } }
$me = $null; $tok = $null
while (-not $me) {
    Write-Host "`nOn that page press Ctrl+A, then Ctrl+C. Then come back here. Don't paste anything." -ForegroundColor Cyan
    if ((Read-Host 'Press Enter when it is copied (or type Q to quit)') -eq 'Q') { Stop-WithMessage 'Stopped. Nothing was changed.' }
    $clip = [string]((Get-Clipboard) -join '')
    if ($clip -match 'eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+') { $tok = $Matches[0] }
    else { Write-Host 'No token found in what you copied. Are you signed in to iNaturalist in that browser?' -ForegroundColor Yellow; continue }
    try { $me = ((New-Client $tok).DownloadString("$Api/users/me") | ConvertFrom-Json).results[0] }
    catch { Write-Host "iNaturalist refused that token: $($_.Exception.Message)`nRefresh the token page and copy it again." -ForegroundColor Yellow; $tok = $null }
}
$clip = $null; try { Set-Clipboard -Value ' ' } catch { }   # don't leave the token on the clipboard
if ($me.login -ne $Login) { Stop-WithMessage "Signed in as $($me.login), expected $Login. Nothing was changed." }
Write-Host "Signed in as $($me.login)." -ForegroundColor Green
if ($todo.Count) {
$bk = Join-Path $Root ('inat-notes-backup-{0}.json' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$save = @($todo | ForEach-Object { [pscustomobject]@{ id = $_.id; old = [string]$live[$_.id].description; new = $_.new; oldset = $(if ($_.set) { Pin-Now $live[$_.id] } else { $null }) } })
[IO.File]::WriteAllText($bk, (ConvertTo-Json -InputObject $save -Depth 4), $Utf8)
Write-Host "Current notes saved to $bk"
}

$n = 0
foreach ($w in $todo) {
    $n++
    $before = Photo-Ids $live[$w.id]
    $fields = @{ description = $w.new }
    if ($w.set) { foreach ($k in 'latitude','longitude','observed_on_string') { $fields[$k] = $w.set.$k } }
    $body = ConvertTo-Json -Compress -Depth 4 @{ ignore_photos = 1; observation = $fields }
    try {
        $c = New-Client $tok; $c.Headers['Content-Type'] = 'application/json; charset=utf-8'
        $null = $c.UploadData("$Api/observations/$($w.id)", 'PUT', $Utf8.GetBytes($body))
        Start-Sleep -Milliseconds ([int]($DelaySec * 1000))
        $after = @(Get-Obs @($w.id) $tok)[0]
    } catch { $tok = $null; Stop-WithMessage "$($w.id) FAILED: $($_.Exception.Message)`nStopped. Run again to continue; finished ones are skipped." }
    if ((Photo-Ids $after) -ne $before) { $tok = $null; Stop-WithMessage "$($w.id): the photo list looks different. STOPPED. Check https://www.inaturalist.org/observations/$($w.id)" }
    if ((Norm $after.description) -ne (Norm $w.new) -or -not (Pin-Done $after $w.set)) { Write-Host "[$n/$($todo.Count)] $($w.id) sent, but iNat still shows the old version (it can lag a minute)" -ForegroundColor Yellow }
    else { Write-Host "[$n/$($todo.Count)] $($w.id) updated, photos unchanged" -ForegroundColor Green }
    if ($n -eq 1 -and $todo.Count -gt 1) {
        Write-Host "`nLook at the first one: https://www.inaturalist.org/observations/$($w.id)" -ForegroundColor Cyan
        if ((Read-Host 'Type GO to do the rest, anything else to stop') -ne 'GO') { $tok = $null; Write-Host 'Stopped. Run again to continue.'; Pause-End; exit 0 }
    }
}
foreach ($a in $addP) {
    try {
        $o = @(Get-Obs @([string]$a.id) $tok)[0]
        if ($o.user.login -ne $Login) { Write-Host "$($a.id): not your observation, photo not added" -ForegroundColor Yellow; continue }
        $was = @($o.observation_photos).Count
        $bd = '----inat' + [guid]::NewGuid().ToString('N')
        $head = "--$bd`r`nContent-Disposition: form-data; name=`"observation_photo[observation_id]`"`r`n`r`n$($a.id)`r`n--$bd`r`nContent-Disposition: form-data; name=`"file`"; filename=`"$(Split-Path -Leaf $a.file)`"`r`nContent-Type: image/jpeg`r`n`r`n"
        $ms = New-Object IO.MemoryStream
        foreach ($part in $Utf8.GetBytes($head), [IO.File]::ReadAllBytes((In-Root $a.file)), $Utf8.GetBytes("`r`n--$bd--`r`n")) { $ms.Write($part, 0, $part.Length) }
        $c = New-Client $tok; $c.Headers['Content-Type'] = "multipart/form-data; boundary=$bd"
        $null = $c.UploadData("$Api/observation_photos", 'POST', $ms.ToArray())
        Add-Content -LiteralPath $added -Value "$($a.id) $($a.file)"
        Write-Host "Added $($a.file) to $($a.id), which had $was photos" -ForegroundColor Green
    } catch { Write-Host "$($a.file) was NOT confirmed as added: $($_.Exception.Message)  Check https://www.inaturalist.org/observations/$($a.id) before running this again." -ForegroundColor Yellow }
}
$tok = $null
if ($bk) { Write-Host "`nDone. To put the old notes back: -Step Undo -Backup `"$(Split-Path -Leaf $bk)`"" } else { Write-Host "`nDone." }
Pause-End
