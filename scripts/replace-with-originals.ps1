# replace-with-originals.ps1
# Replaces the 19 December photos on Wikimedia Commons that went up as iNaturalist 2048 px copies with the phone originals.
# Same file pages, same names: each gets a new version. It only touches a file whose current version is exactly the copy
# uploaded on Dec 22 (checked by SHA-1). Safe to run again: files already replaced are skipped.
param(
    [string]$User = 'Manly unicorn 496',
    [string]$UserCategory = 'Photographs by Manly unicorn 496',
    [string]$SeriesRoot = '',
    [string]$Api = 'https://commons.wikimedia.org/w/api.php',
    [int]$DelaySec = 6,
    [switch]$DryRun,
    [switch]$NoPause,
    [switch]$RefreshExisting,
    [int]$RetryBaseSec = 60
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Up = Join-Path $Root 'commons-upload'
$BatchFile = Join-Path $Up 'upload-batch.csv'
$LogFile = Join-Path $Up 'upload-log.csv'
if (-not $SeriesRoot) { $SeriesRoot = "User:$User/Fall 2026 time series" }
function Stop-WithMessage([string]$msg) { Write-Host "`n$msg" -ForegroundColor Yellow; Read-Host 'Press Enter to close'; exit 1 }
if (-not (Test-Path -LiteralPath $BatchFile)) { Stop-WithMessage "Can't find $BatchFile - run tag-for-commons.ps1 first." }

# ---------------------------------------------------------------- 1. sanity check
$batch = @(Import-Csv -LiteralPath $BatchFile)
$errors = New-Object System.Collections.ArrayList
$seen = @{}
foreach ($b in $batch) {
    $p = Join-Path $Up $b.File
    if (-not (Test-Path -LiteralPath $p)) { [void]$errors.Add("missing file: $($b.File)"); continue }
    if ((Get-Item -LiteralPath $p).Length -lt 10000) { [void]$errors.Add("suspiciously small file: $($b.File)") }
    if ($b.Title -notmatch '\.jpg$') { [void]$errors.Add("title must end in .jpg: $($b.Title)") }
    if ($b.Title -match '[#<>\[\]\|\{\}:/\\]') { [void]$errors.Add("illegal character in title: $($b.Title)") }
    if ([Text.Encoding]::UTF8.GetByteCount($b.Title) -gt 240) { [void]$errors.Add("title too long: $($b.Title)") }
    if ($seen.ContainsKey($b.Title)) { [void]$errors.Add("duplicate title: $($b.Title)") } else { $seen[$b.Title] = $true }
    if (-not ([string]$b.Wikitext).Contains('{{Location|') -and -not ([string]$b.Wikitext).Contains('{{Object location|')) { [void]$errors.Add("page for $($b.File) has no location") }
    foreach ($need in '{{self|', '|author=', '{{Taken on|', '[[Category:', 'inaturalist.org/observations/') {
        if (-not ([string]$b.Wikitext).Contains($need)) { [void]$errors.Add("page for $($b.File) has no $need") }
    }
}
# series pages, built from the batch (uploaded titles only, once uploading has happened)
function Get-Done() {
    $d = @{}
    if (Test-Path -LiteralPath $LogFile) { foreach ($r in (Import-Csv -LiteralPath $LogFile)) { if ($r.Status -eq 'uploaded') { $d[$r.File] = $r } } }
    return $d
}
function Build-SeriesPages([hashtable]$done, [bool]$all) {
    $pages = [ordered]@{}
    $rows = @($batch | Where-Object { $_.SeriesPage -and ($all -or $done.ContainsKey($_.File)) })
    $groups = @($rows | Group-Object SeriesPage | Sort-Object Name)
    foreach ($g in $groups) {
        $f = $g.Group[0]
        $obsLinks = (@($g.Group | Sort-Object Date | ForEach-Object { $_.Obs } | Select-Object -Unique) | ForEach-Object { "[https://www.inaturalist.org/observations/$_ $_]" }) -join ' &middot; '
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.AppendLine("A time series photographed by [[User:$User|$User]] in fall 2026 ($($f.Group)). Photos in the order they were taken; each links to its iNaturalist observation.")
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine("iNaturalist observations: $obsLinks")
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine('<gallery mode="packed" heights="220">')
        foreach ($r in ($g.Group | Sort-Object Date, File)) {
            [void]$sb.AppendLine("File:$($r.Title)|$($r.Date) &middot; ''$($r.Sci)''$(if ($r.Kind) { ' ' + $r.Kind }) &middot; [https://www.inaturalist.org/observations/$($r.Obs) iNat $($r.Obs)]")
        }
        [void]$sb.AppendLine('</gallery>')
        [void]$sb.AppendLine('')
        [void]$sb.AppendLine("Back to [[$SeriesRoot|all fall 2026 time series]].")
        $pages[$g.Name] = $sb.ToString()
    }
    $ix = New-Object System.Text.StringBuilder
    [void]$ix.AppendLine("Time series of fungi (and company) photographed by [[User:$User|$User]] in fall 2026, mostly at Saint John's, Collegeville, Minnesota. Each series follows the same organisms over days or weeks.")
    foreach ($grp in ($rows | Group-Object Group | Sort-Object Name)) {
        [void]$ix.AppendLine(''); [void]$ix.AppendLine("== $($grp.Name) ==")
        foreach ($s in ($grp.Group | Group-Object SeriesPage | Sort-Object Name)) {
            [void]$ix.AppendLine("* [[$($s.Name)|$($s.Group[0].Series)]] - $($s.Count) photos")
        }
    }
    [void]$ix.AppendLine(''); [void]$ix.AppendLine("All uploads: [[:Category:$UserCategory]]")
    $pages[$SeriesRoot] = $ix.ToString()
    return $pages
}
$previewPages = Build-SeriesPages @{} $true
$pv = New-Object System.Text.StringBuilder
foreach ($k in $previewPages.Keys) { [void]$pv.AppendLine("################ $k"); [void]$pv.AppendLine($previewPages[$k]) }
[IO.File]::WriteAllText((Join-Path $Up 'series-pages-preview.txt'), $pv.ToString(), (New-Object Text.UTF8Encoding $true))

$done = Get-Done
$todo = @($batch | Where-Object { -not $done.ContainsKey($_.File) })
Write-Host "Sanity check: $($batch.Count) files, $($done.Count) already uploaded, $($todo.Count) to go, $($previewPages.Count - 1) series pages + index."
if ($errors.Count) {
    Write-Host "PROBLEMS ($($errors.Count)) - nothing will be uploaded until these are fixed:" -ForegroundColor Yellow
    $errors | Select-Object -First 30 | ForEach-Object { Write-Host "  $_" }
    Stop-WithMessage 'Fix these (or tell Claude), then run again.'
}
Write-Host 'All files and pages pass. Series pages previewed in commons-upload\series-pages-preview.txt.'
if ($DryRun) { Write-Host "`nDry run - nothing was sent."; Read-Host 'Press Enter to close'; exit 0 }

# ---------------------------------------------------------------- 2. log in
Add-Type -AssemblyName System.Net.Http
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$handler = New-Object System.Net.Http.HttpClientHandler
$handler.CookieContainer = New-Object System.Net.CookieContainer
$client = New-Object System.Net.Http.HttpClient($handler)
$client.Timeout = [TimeSpan]::FromMinutes(10)
$client.DefaultRequestHeaders.Add('User-Agent', "CommonsUploader/1.0 (https://commons.wikimedia.org/wiki/User:$($User -replace ' ', '_'))")
function Read-Json($resp) { return ($resp.Content.ReadAsStringAsync().Result | ConvertFrom-Json) }
function Api-Get([string]$query) { return Read-Json ($client.GetAsync("$Api`?$query&format=json&formatversion=2").Result) }
function Api-Post([hashtable]$fields) {
    $pairs = New-Object 'System.Collections.Generic.List[System.Collections.Generic.KeyValuePair[string,string]]'
    $fields['format'] = 'json'; $fields['formatversion'] = '2'
    foreach ($k in $fields.Keys) { $pairs.Add((New-Object 'System.Collections.Generic.KeyValuePair[string,string]' $k, ([string]$fields[$k]))) }
    $content = [System.Net.Http.FormUrlEncodedContent]::new($pairs)
    return Read-Json ($client.PostAsync($Api, $content).Result)
}

Write-Host "`nLog in with a bot password (make one at https://commons.wikimedia.org/wiki/Special:BotPasswords"
Write-Host "with grants: 'Upload new files' and 'Edit existing pages' + 'Create, edit, and move pages')."
$botName = Read-Host "Bot login name (looks like '$User@something')"
if ([Console]::IsInputRedirected) { $pw = [Console]::In.ReadLine() }   # only when input is piped (automated test), never at a keyboard
else {
    $sec = Read-Host 'Bot password (not shown)' -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    try { $pw = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}
$lt = (Api-Get 'action=query&meta=tokens&type=login').query.tokens.logintoken
$login = Api-Post @{ action = 'login'; lgname = $botName; lgpassword = $pw; lgtoken = $lt }
$pw = $null
if ($login.login.result -ne 'Success') { Stop-WithMessage "Login failed: $($login.login.result) $($login.login.reason)" }
Write-Host "Logged in as $($login.login.lgusername)."
function Get-Csrf() { return (Api-Get 'action=query&meta=tokens').query.tokens.csrftoken }
$csrf = Get-Csrf


# ---------------------------------------------------------------- 3. replace
$list = @'
772967713_20261209_092151.jpg|Flammulina velutipes, Collegeville MN, 2026-12-09 (iNaturalist photo 772967713).jpg|3c8588b828e231386eac637bfa0739f6c1121d70|19c7a61d2df7367fc576abdaad3b1f007baac0e2
772967743_20261209_092156.jpg|Flammulina velutipes, Collegeville MN, 2026-12-09 (iNaturalist photo 772967743).jpg|e623e73a116db7a437330df06ffbbe8b6ead1a75|800de82bf2cb49845c6a6b1b38ff781849ec9a17
772967757_20261209_092148.jpg|Flammulina velutipes, Collegeville MN, 2026-12-09 (iNaturalist photo 772967757).jpg|048ca56d89a14b45f2c1390e5341e1f626ade133|bf00fce6bbda2e5113d9a18d3a3ec57172e9f6dd
772967775_20261209_092204.jpg|Flammulina velutipes, Collegeville MN, 2026-12-09 (iNaturalist photo 772967775).jpg|6432251581bb3451564840e113a3f019b7b08bb4|86a8f1fc4fc6b2c2bfc6b12b2000e70985bb0ad3
772967789_20261209_092242.jpg|Flammulina velutipes, Collegeville MN, 2026-12-09 (iNaturalist photo 772967789).jpg|22414d90632af061a55ffdc1600fbfca4887dc23|0f377228890157773430586f2c90fc7aa1189fd2
772967815_20261209_092214.jpg|Flammulina velutipes, Collegeville MN, 2026-12-09 (iNaturalist photo 772967815).jpg|d6c221a44f0af1577237a94f59acee8668a7e31c|fad107c6e616f9751805c819a0a914050b3b01e5
772967828_20261209_092234.jpg|Flammulina velutipes, Collegeville MN, 2026-12-09 (iNaturalist photo 772967828).jpg|1800e741e9c553237250c8e20f020038717b15df|32647c4fbe17344b28545ecc09ef52a968163ed0
776712965_20261221_194902.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776712965).jpg|2fd386fad33d7d0cba5c3f89ac5661afa28c3953|1cd3bd983a022215fd56e80f4a2f7ea8d4429208
776712975_20261221_195002.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776712975).jpg|d67f9b42fc8d36c7ca91c1fcb1b54a2132d148f8|c766b122c3bab5634401402e33817e89b172090d
776712985_20261221_194847.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776712985).jpg|105603ba8ee33d2143ddd61823ab0a87fcf83d33|5c16b63ede44e9b1031093e2692e6a22e856d13f
776712994_20261221_194926.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776712994).jpg|7f66adbbd987fb567847dfadb07fdf10303fef8d|8aa4c3711f04287ef3b76560c26c680cb161a8ad
776713009_20261221_195019.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776713009).jpg|ed8a333a71f369b75ff0219f1734ad97f5cd9361|b50c81afbf090a0b334039424cea66f6a37c8247
776713021_20261221_195215.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776713021).jpg|40688dc7a6ea7157c46d04d4a50210b7b0d9329d|7042019608e5df1a252eae6b08c90b557e461adb
776715704_20261221_200516.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776715704).jpg|3111e0a9193e8495e5de61d3756704db5e1a7050|a6f6868c5b4248008c7ff90ab78b6a27990d3266
776715721_20261221_200334.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776715721).jpg|0d9bb654b8aa01c5c46256ce6ff2083d94dda1ba|37a4d79dee223fefbeda8c5d294d95106cbe6da3
776715767_20261221_200100.jpg|Flammulina velutipes, Collegeville MN, 2026-12-21 (iNaturalist photo 776715767).jpg|e7b9524250b2734ccc7345fd2babc1768e8fc730|788e63d5d7fde9f50b698440562d707781c67a1f
776726477_20261221_204624.jpg|Pholiota aurivella, Collegeville MN, 2026-12-21 (iNaturalist photo 776726477).jpg|663160ac4a6c5fcd1c110d4ad62e2776eb8ce57d|1a81ba8b54da2d990036f7501e1bfae526140b4d
776726489_20261221_204737.jpg|Pholiota aurivella, Collegeville MN, 2026-12-21 (iNaturalist photo 776726489).jpg|91da706200fd21995b3729aea3aef74e5b2e616f|41fb9123a36326403d96e40f8f61c43e675e3e29
776726502_20261221_204831.jpg|Pholiota aurivella, Collegeville MN, 2026-12-21 (iNaturalist photo 776726502).jpg|1f6ac29299961912e33960d685034e19bf457619|e997e4e1cd0d42ec29fabf79f06686375bef9880
'@ -split "`r?`n" | Where-Object { $_ }
function Live-Sha([string]$title) {
    $r = Api-Get ("action=query&prop=imageinfo&iiprop=sha1&titles=" + [uri]::EscapeDataString("File:$title"))
    return [string]$r.query.pages[0].imageinfo[0].sha1
}
function Send-Version([string]$file, [string]$title) {
    $mp = New-Object System.Net.Http.MultipartFormDataContent
    $fields = [ordered]@{ action = 'upload'; format = 'json'; formatversion = '2'; filename = $title; ignorewarnings = '1'
        comment = 'Full-resolution phone original of the same photo, replacing the 2048 px copy (own work)'; token = $csrf }
    foreach ($k in $fields.Keys) { $mp.Add((New-Object System.Net.Http.StringContent([string]$fields[$k], [Text.Encoding]::UTF8)), $k) }
    $fc = [System.Net.Http.ByteArrayContent]::new([IO.File]::ReadAllBytes((Join-Path $Up $file)))
    $fc.Headers.ContentType = New-Object System.Net.Http.Headers.MediaTypeHeaderValue('image/jpeg')
    $mp.Add($fc, 'file', $file)
    return Read-Json ($client.PostAsync($Api, $mp).Result)
}
$ok = 0; $already = 0; $fail = 0; $paused = [bool]$NoPause; $stopped = $false
foreach ($line in $list) {
    $file, $title, $oldSha, $newSha = $line -split '\|'
    $mine = (Get-FileHash -LiteralPath (Join-Path $Up $file) -Algorithm SHA1).Hash.ToLower()
    if ($mine -ne $newSha) { Write-Host "  the local file is not the one expected, left alone: $file" -ForegroundColor Yellow; $fail++; continue }
    $tries = 0
    while ($true) {
        $tries++; $live = ''; $res = $null
        try {
            $live = Live-Sha $title
            if ($live -eq $newSha) { if ($tries -gt 1) { $ok++; Write-Host "  replaced: $title" } else { $already++; Write-Host "  already replaced: $title" }; break }
            if ($live -ne $oldSha) { $fail++; Write-Host "  someone changed this file, left alone: $title" -ForegroundColor Yellow; break }
            $res = Send-Version $file $title
        } catch { $res = [pscustomobject]@{ error = [pscustomobject]@{ code = 'network'; info = $_.Exception.Message } } }
        if ($res.upload.result -eq 'Success') { $ok++; Write-Host "  replaced: $title"; break }
        $code = [string]$res.error.code
        if ($code -eq 'badtoken' -and $tries -le 2) { $csrf = Get-Csrf; continue }
        if (($code -eq 'ratelimited' -or $code -eq 'maxlag' -or $code -eq 'network' -or $code -like '*backend*') -and $tries -le 6) {
            $wait = $RetryBaseSec * $tries; Write-Host "  $code - waiting $wait s and retrying" -ForegroundColor Yellow; Start-Sleep -Seconds $wait; continue
        }
        $fail++; Write-Host "  FAILED $title : $code $($res.error.info)" -ForegroundColor Yellow; break
    }
    if (-not $paused -and $ok -eq 1) {
        $paused = $true
        Write-Host "`
First one is live: https://commons.wikimedia.org/wiki/File:$([uri]::EscapeDataString(($title -replace ' ', '_')))"
        if ((Read-Host 'Open it, check it. Type GO to replace the rest, anything else to stop') -ne 'GO') { $stopped = $true; break }
    }
    if ($ok) { Start-Sleep -Seconds $DelaySec }
}
Write-Host "`
$ok replaced, $already already done, $fail not replaced."
"$(Get-Date -Format s) | $ok replaced, $already already done, $fail not replaced" | Add-Content -LiteralPath (Join-Path $Up 'replace-log.txt')
Read-Host 'Done. Go back to the chat and say done. Press Enter to close'
