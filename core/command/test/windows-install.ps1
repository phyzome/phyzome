# The package and the install line for Windows, as somebody meets them who has never seen phyzome. Only for a machine that is thrown away
# afterwards: it makes a user and takes it away again.
#   windows-install.ps1 PHYZOME.exe EMPTY_FOLDER        from PowerShell 7, as an administrator; nothing is played
param([Parameter(Mandatory)][string]$Program, [Parameter(Mandatory)][string]$Room)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding($false)
$script:bad = 0
function Judge($what, $good, $more = '') { if ($good) { "good  $what" } else { $script:bad++; "WRONG $what | $($more | Out-String)" } }
$core = Split-Path (Split-Path $PSScriptRoot)
$at = 'http://127.0.0.1:8123'
New-Item -ItemType Directory $Room | Out-Null; $Room = (Resolve-Path $Room).Path
& "$core\command\windows\pack.ps1" $Program "$Room\one" $at; & "$core\command\windows\pack.ps1" $Program "$Room\two" $at
$zip = Get-Item "$Room\one\web\releases\*\*.zip"
Judge 'packed twice, the same bytes' ((Get-FileHash $zip).Hash -eq (Get-FileHash "$Room\two\web\releases\*\*.zip").Hash)
"the package: $($zip.Name), $($zip.Length) bytes"; Get-ChildItem "$Room\one\phyzome-*" | ForEach-Object { "   $($_.Name) $($_.Length)" }
$server = Start-Process python -ArgumentList '-I', '-m', 'http.server', '8123', '--bind', '127.0.0.1', '--directory', "`"$Room\one\web`"" -PassThru -WindowStyle Hidden -RedirectStandardError "$Room\server.txt" -RedirectStandardOutput "$Room\server-out.txt"
try {
for ($i = 0; $i -lt 50; $i++) { try { Invoke-RestMethod "$at/install.ps1" | Out-Null; break } catch { Start-Sleep -Milliseconds 200 } }
$sums = @{}; foreach ($l in Get-Content "$PSScriptRoot\same_sound.txt") { if ($l -match '^([0-9a-f]{64})  (.+)$') { $sums[$Matches[1]] = $Matches[2] } }

# A new user without an administrator's rights, with a space and an accent in the name, in each of the three shells.
$song = [regex]::Match((Get-Content -Raw -Encoding utf8 "$core\README.md").Replace("`r`n", "`n"), '(?s)## A first song\n\n```sh\n(.*?)```').Groups[1].Value.Trim() -split "`n"
$open = "$env:PUBLIC\phyzome-try"; New-Item -ItemType Directory $open | Out-Null; icacls $open /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
$user = "Zo$([char]0xEB) M$([char]0xFC)ller"
$secret = ConvertTo-SecureString ("aA1!" + [guid]::NewGuid()) -AsPlainText -Force
New-LocalUser $user -Password $secret | Out-Null; Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $user
$who = New-Object pscredential "$env:COMPUTERNAME\$user", $secret
$lines = ($song -join "`r`n") + "`r`n"
# Started like this, the new user would be given the folders of whoever starts it.
$own = "`$env:USERPROFILE = [Environment]::GetFolderPath('UserProfile'); `$env:LOCALAPPDATA = `"`$env:USERPROFILE\AppData\Local`"; `$env:APPDATA = `"`$env:USERPROFILE\AppData\Roaming`"; `$env:TEMP = `$env:TMP = `"`$env:LOCALAPPDATA\Temp`"; `$env:HOMEPATH = `$env:USERPROFILE.Substring(2); [void][IO.Directory]::CreateDirectory(`$env:TEMP); if (`$PSVersionTable.PSVersion.Major -eq 5) { `$env:PSModulePath = `"`$env:ProgramFiles\WindowsPowerShell\Modules;`$env:windir\System32\WindowsPowerShell\v1.0\Modules`" }`r`n"
$begin = $own + "`$ErrorActionPreference = 'Continue'`r`nSet-Location `$env:USERPROFILE`r`n`"home: `$env:USERPROFILE; admin: `$(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')); shell: `$(`$PSVersionTable.PSVersion)`"`r`n"
$put = "irm $at/install.ps1 | iex`r`n`$env:Path = `"`$env:LOCALAPPDATA\Programs\phyzome\bin;`" + `$env:Path`r`n"
$away = "powershell -NoProfile -ExecutionPolicy Bypass -File `"`$env:LOCALAPPDATA\Programs\phyzome\share\phyzome\remove.ps1`"`r`n`"left: `$(Test-Path `"`$env:LOCALAPPDATA\Programs\phyzome\bin`")`"`r`n"
$mark = New-Object Text.UTF8Encoding($true)
foreach ($s in 'powershell', 'pwsh') {
    [IO.File]::WriteAllText("$open\$s.ps1", $begin + "mkdir $s | Out-Null; cd $s`r`n" + $put + $lines + "copy night.wav $open\$s.wav`r`n" + $away, $mark)
}
[IO.File]::WriteAllText("$open\cmd.cmd", "@echo off`r`ncd /d `"%USERPROFILE%`"`r`nmkdir cmd`r`ncd cmd`r`nchcp`r`npowershell -NoProfile -Command `"irm $at/install.ps1 | iex`"`r`nset `"PATH=%LOCALAPPDATA%\Programs\phyzome\bin;%PATH%`"`r`n$lines" +
    "copy night.wav $open\cmd.wav`r`npowershell -NoProfile -ExecutionPolicy Bypass -File `"%LOCALAPPDATA%\Programs\phyzome\share\phyzome\remove.ps1`"`r`nif not exist `"%LOCALAPPDATA%\Programs\phyzome\bin`" echo left: False`r`n")
[IO.File]::WriteAllText("$open\in-cmd.ps1", $own + "cmd.exe /d /c $open\cmd.cmd`r`n", $mark)
foreach ($s in 'powershell', 'pwsh', 'cmd') {
    $exe = (Get-Command $(if ($s -eq 'cmd') { 'powershell.exe' } else { "$s.exe" })).Source
    $words = "-NoProfile -ExecutionPolicy Bypass -File $open\$(if ($s -eq 'cmd') { 'in-cmd' } else { $s }).ps1"
    $p = Start-Process $exe -ArgumentList $words -Credential $who -LoadUserProfile -WorkingDirectory $open -PassThru -RedirectStandardOutput "$Room\$s.out" -RedirectStandardError "$Room\$s.err"
    if (-not $p.WaitForExit(60000)) { $p.Kill($true) }
    $out = (Get-Content -Raw "$Room\$s.out") + (Get-Content -Raw "$Room\$s.err"); "---- $s, as a new user"; $out; '----'
    Judge "a new user, $s`: installed, without administrator" ($out -match 'ok: phyzome \S+ is in' -and ($s -eq 'cmd' -or $out -match 'admin: False')) $out
    Judge "a new user, $s`: the first song sounds as on a Mac" ((Test-Path "$open\$s.wav") -and $sums.ContainsKey((Get-FileHash "$open\$s.wav").Hash.ToLowerInvariant()))
    Judge "a new user, $s`: taken away again" ($out -match 'ok: phyzome is out of' -and $out -match 'left: False')
}

# Installing over, beside and against what is there.
function Get-It($shell, $to) { (& $shell -NoProfile -Command "& ([scriptblock]::Create((irm $at/install.ps1))) '$($to.Replace("'", "''"))'; exit `$LASTEXITCODE" 2>&1 | Out-String); $script:ended = $LASTEXITCODE }
foreach ($shell in 'powershell', 'pwsh') {
    $to = "$Room\Zo$([char]0xEB)'s M$([char]0xFC)sik $([char]0x97F3)$([char]0x697D) $shell"
    $a = Get-It $shell $to; Judge "$shell`: into a folder with spaces and letters that are not English" ($ended -eq 0 -and (Test-Path "$to\bin\phyzome.exe")) $a
    $a = Get-It $shell $to; Judge "$shell`: brought up to date" ($ended -eq 0 -and $a -match 'up to date') $a
    & "$to\bin\phyzome.exe" new "$Room\$shell song" --bars 400 | Out-Null; & "$to\bin\phyzome.exe" add "$Room\$shell song" round_bass --notes '[[0,900,40,100]]' | Out-Null;
    $p = Start-Process "$to\bin\phyzome.exe" -ArgumentList 'render', "`"$Room\$shell song`"", "`"$Room\$shell.wav`"" -PassThru -WindowStyle Hidden
    $a = Get-It $shell $to; $ran = -not $p.HasExited; $p.WaitForExit()
    Judge "$shell`: brought up to date while it is running ($ran)" ($ended -eq 0 -and $p.ExitCode -eq 0) $a
    $a = Get-It $shell $to; Judge "$shell`: nothing is left of that" (-not (Get-ChildItem -Recurse -Force -File $to | Where-Object Name -like '.phyzome*')) $a
    Add-Content "$to\share\phyzome\SKILL.md" 'mine'
    $a = Get-It $shell $to; Judge "$shell`: a changed file is not written over" ($ended -eq 1 -and (Get-Content -Raw "$to\share\phyzome\SKILL.md") -match 'mine') $a
    $a = & $shell -NoProfile -ExecutionPolicy Bypass -File "$to\share\phyzome\remove.ps1" 2>&1 | Out-String
    Judge "$shell`: nor taken away" ($LASTEXITCODE -eq 1 -and (Test-Path "$to\share\phyzome\SKILL.md") -and -not (Test-Path "$to\bin")) $a
    # The unpacked package in such a folder too, and its own script started as a file.
    $far = "$Room\$([char]0x97F3)$([char]0x697D) o'f $shell"; New-Item -ItemType Directory $far | Out-Null; Copy-Item (Get-Item "$Room\one\phyzome-*").FullName "$far\it" -Recurse
    $a = & $shell -NoProfile -ExecutionPolicy Bypass -File "$far\it\install.ps1" "$far\to here" 2>&1 | Out-String
    Judge "$shell`: install.ps1 from and into such a folder" ($LASTEXITCODE -eq 0 -and (& "$far\to here\bin\phyzome.exe" version) -match '^ok: ') $a
    $a = & $shell -NoProfile -ExecutionPolicy Bypass -File "$far\to here\share\phyzome\remove.ps1" 2>&1 | Out-String
    Judge "$shell`: and out of it" ($LASTEXITCODE -eq 0 -and -not (Test-Path "$far\to here\bin")) $a
    $to = "$Room\theirs $shell"; New-Item -ItemType Directory "$to\bin" | Out-Null; Set-Content "$to\bin\phyzome.exe" 'theirs'
    $a = Get-It $shell $to; Judge "$shell`: a file of somebody else stays" ($ended -eq 1 -and (Get-Content "$to\bin\phyzome.exe") -eq 'theirs' -and -not (Test-Path "$to\share")) $a
}
$whole = [IO.File]::ReadAllBytes($zip); $broken = $whole.Clone(); $broken[1000] = $broken[1000] -bxor 1; [IO.File]::WriteAllBytes($zip, $broken)
$a = Get-It 'powershell' "$Room\broken"; Judge 'one wrong byte: nothing is installed' ($ended -eq 1 -and $a -match 'not what was published' -and -not (Test-Path "$Room\broken")) $a
[IO.File]::WriteAllBytes($zip, $whole)

# Fetched by a browser: Windows marks the file, and what Explorer takes out of it.
$marked = "$Room\marked"; New-Item -ItemType Directory "$marked\out" | Out-Null; Copy-Item $zip "$marked\it.zip"
Set-Content "$marked\it.zip" -Stream Zone.Identifier "[ZoneTransfer]`r`nZoneId=3`r`nHostUrl=https://phyzome.com/"
$shellApp = New-Object -ComObject Shell.Application
$shellApp.NameSpace("$marked\out").CopyHere($shellApp.NameSpace("$marked\it.zip").Items(), 0x614)
$exe = $null; for ($i = 0; $i -lt 50 -and -not $exe; $i++) { Start-Sleep -Milliseconds 200; $exe = Get-Item "$marked\out\*\phyzome.exe" -ErrorAction SilentlyContinue }
if ($exe) {
    Start-Sleep 2; "---- marked as coming from the internet, unpacked as Explorer does it: $(Get-Content $exe -Stream Zone.Identifier -ErrorAction SilentlyContinue)"
    'started from cmd:'; cmd /d /c "`"$exe`" --version" 2>&1; "ended with $LASTEXITCODE"
    'started from PowerShell 5.1:'; powershell -NoProfile -Command "& '$exe' --version" 2>&1; "ended with $LASTEXITCODE"
    'its install.ps1, where scripts are allowed as RemoteSigned:'; powershell -NoProfile -ExecutionPolicy RemoteSigned -File "$(Split-Path $exe)\install.ps1" "$Room\from-marked" 2>&1; "ended with $LASTEXITCODE"
    'and with Bypass:'; powershell -NoProfile -ExecutionPolicy Bypass -File "$(Split-Path $exe)\install.ps1" "$Room\from-marked" 2>&1; "ended with $LASTEXITCODE"
    # The window that Windows may show belongs to whoever starts the program, so that is somebody who can be ended.
    'opened as by a double click:'; $p = Start-Process powershell -ArgumentList '-NoProfile', '-Command', "`"Start-Process '$exe' -ArgumentList '--version' -Wait`"" -PassThru
    if ($p.WaitForExit(20000)) { "it started, and ended with $($p.ExitCode)" } else { "it stands still: a window waits for an answer. Titles: $((Get-Process | Where-Object MainWindowTitle | ForEach-Object { $_.ProcessName + ': ' + $_.MainWindowTitle }) -join '; ')"; $p.Kill($true) }
    "----"
} else { '---- Explorer took nothing out of the archive here; not tried' }

# What Defender says to the archive and the program.
$d = Get-ChildItem "$env:ProgramData\Microsoft\Windows Defender\Platform\*\MpCmdRun.exe", "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
if ($d) {
    & $d -SignatureUpdate | Select-Object -Last 2
    try { Get-MpComputerStatus | Select-Object AMProductVersion, AntivirusSignatureVersion, AntivirusSignatureLastUpdated, RealTimeProtectionEnabled | Format-List | Out-String } catch { "$_" }
    foreach ($f in $zip.FullName, (Get-Item "$Room\one\phyzome-*\phyzome.exe").FullName) { $a = & $d -Scan -ScanType 3 -File $f -DisableRemediation 2>&1 | Out-String; $a
        if ($a -match 'found no threats|found \d+ threats|Threat ') { Judge "Defender finds nothing in $(Split-Path -Leaf $f)" ($a -match 'found no threats') $a } else { "not tried: Defender did not look at $(Split-Path -Leaf $f)" } }
} else { 'no Defender here; not tried' }
} finally {
    # A server that goes on would keep whoever started this waiting.
    Stop-Process $server -ErrorAction SilentlyContinue; if ($user) { Remove-LocalUser $user -ErrorAction SilentlyContinue }
}
if ($bad) { "$bad wrong"; exit 1 }; 'all good'; exit 0
