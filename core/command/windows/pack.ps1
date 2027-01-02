# Lays a built phyzome.exe ready to be handed over, in a new folder; on Windows, as the program itself writes the pages:
#   phyzome-NUMBER-windows-x86_64\       the program, install.ps1, SKILL.md for agents, all licence texts
#   web\                                 just what goes onto the web, each file at its own path below ADDRESS, as in command/lay.sh:
#     install.ps1                        what the install line fetches, made of get.ps1: it knows the sum of the file below
#     releases\NUMBER\phyzome-NUMBER-windows-x86_64.zip    the folder above as one file; the same program gives the same bytes
#     releases\NUMBER\SHA256SUMS-windows
#   pack.ps1 PHYZOME.exe NEW_FOLDER [ADDRESS]
param([Parameter(Mandatory)][string]$Program, [Parameter(Mandatory)][string]$Out, [string]$Address = 'https://phyzome.com')
$ErrorActionPreference = 'Stop'
$here = Split-Path $PSScriptRoot; $top = Split-Path (Split-Path $here); $utf8 = New-Object Text.UTF8Encoding($false)
if (Test-Path -LiteralPath $Out) { throw "$Out is there already" }
[Console]::OutputEncoding = $utf8
function Page([string[]]$words) { $t = (& $Program @words) -join "`n"; if ($LASTEXITCODE -ne 0) { throw "phyzome $words" }; $t + "`n" }
$licences = Page 'guide', 'licences'
if ($licences -notmatch 'under the Apache License 2\.0') { throw "$Program does not name these terms; nothing was laid" }
$number = [regex]::Match((Page '--version'), '(?m)^number: (.+)$').Groups[1].Value
if (-not $number) { throw "$Program does not say its number" }
$name = "phyzome-$number-windows-x86_64"
$in = (New-Item -ItemType Directory "$Out\$name").FullName; $files = (New-Item -ItemType Directory "$Out\web\releases\$number").FullName; $web = Split-Path (Split-Path $files)
$lf = { param($path) [IO.File]::ReadAllText($path).Replace("`r`n", "`n") }
Copy-Item -LiteralPath $Program "$in\phyzome.exe"
[IO.File]::WriteAllText("$in\install.ps1", (& $lf "$PSScriptRoot\install.ps1"), $utf8)
[IO.File]::WriteAllText("$in\SKILL.md", (Page 'guide', 'skill'), $utf8)
$line = "`n`n$('-' * 64)`n`n"
foreach ($f in "$top\LICENSE", "$top\NOTICE", "$top\TRADEMARKS.md", "$here\licences\language-third-party.md", "$here\licences\unicode.txt", "$here\licences\drums.txt", "$here\licences\strings.txt") { $licences += $line + (& $lf $f) }
[IO.File]::WriteAllText("$in\LICENCES.txt", $licences, $utf8)
foreach ($f in 'LICENSE', 'NOTICE', 'TRADEMARKS.md') { [IO.File]::WriteAllText("$in\$f", (& $lf "$top\$f"), $utf8) }
Add-Type -AssemblyName System.IO.Compression
$stream = [IO.File]::Create("$files\$name.zip"); $zip = New-Object IO.Compression.ZipArchive($stream, [IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($f in (Get-ChildItem -LiteralPath $in -File | Sort-Object Name)) {
        $e = $zip.CreateEntry("$name/$($f.Name)", [IO.Compression.CompressionLevel]::Optimal)
        $e.LastWriteTime = New-Object DateTimeOffset(2026, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
        $w = $e.Open(); $b = [IO.File]::ReadAllBytes($f.FullName); $w.Write($b, 0, $b.Length); $w.Dispose()
    }
} finally { $zip.Dispose(); $stream.Dispose() }
$sum = (Get-FileHash -LiteralPath "$files\$name.zip" -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$files\SHA256SUMS-windows", "$sum  $name.zip`n", $utf8)
$get = (& $lf "$PSScriptRoot\get.ps1").Replace('@ADDRESS@', $Address).Replace('@FILES@', "$Address/releases/$number").Replace('@NAME@', $name).Replace('@SUM@', $sum)
[IO.File]::WriteAllText("$web\install.ps1", $get, $utf8)
"$Out is ready; what goes onto the web is in $Out\web"
