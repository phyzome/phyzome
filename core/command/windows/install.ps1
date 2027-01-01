# Puts phyzome into a folder you name, brings it up to date there, or takes it away again. Nothing is written anywhere else, no setting of
# Windows is changed, and no song is touched. No administrator is needed.
#   powershell -ExecutionPolicy Bypass -File install.ps1 FOLDER           FOLDER\bin\phyzome.exe and FOLDER\share\phyzome
#   powershell -ExecutionPolicy Bypass -File install.ps1 -Remove FOLDER   the same as FOLDER\share\phyzome\remove.ps1
# Only letters every code page has stand in here: Windows PowerShell 5.1 reads a file without a mark in the code page of the country.
param([string]$Folder, [switch]$Remove, [string]$From)
$file = $MyInvocation.MyCommand.Path
& {
    param($Folder, $Remove, $From, $file)
    $ErrorActionPreference = 'Stop'
    $names = 'bin/phyzome.exe', 'share/phyzome/LICENCES.txt', 'share/phyzome/SKILL.md', 'share/phyzome/remove.ps1'
    function No($why) { throw (New-Object System.OperationCanceledException $why) }
    function Sum($path) { (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() }
    function At($name) { Join-Path $to ($name.Replace('/', '\')) }
    function Lies($path) { Test-Path -LiteralPath $path }
    function Is-Link($path) { (Lies $path) -and ((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) }
    # Whether this file is still as it was put there.
    function Ours($name) { $p = At $name; (Test-Path -LiteralPath $list -PathType Leaf) -and (Test-Path -LiteralPath $p -PathType Leaf) -and -not (Is-Link $p) -and ([IO.File]::ReadAllLines($list) -ccontains "$(Sum $p)  $name") }
    # In place of what is there, in one step; a program that is running keeps its file under another name until it ends.
    function Put($new, $name) {
        $p = At $name
        if (Lies $p) {
            $old = Join-Path (Split-Path $p) ".phyzome-old-$PID-$([IO.Path]::GetRandomFileName())"
            [IO.File]::Replace($new, $p, $old, $true)
            try { [IO.File]::Delete($old) } catch { }
        } else { [IO.File]::Move($new, $p) }
    }
    try {
        if ($file -and (Split-Path -Leaf $file) -eq 'remove.ps1' -and -not $Folder) { $Remove = $true; $Folder = Split-Path (Split-Path (Split-Path $file)) }
        if (-not $Folder) { No 'say one folder: install.ps1 FOLDER, or install.ps1 -Remove FOLDER' }
        $to = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Folder)
        $own = Join-Path $to 'share\phyzome'; $list = Join-Path $own 'files.txt'
        # Nothing is written through a link, and nothing where a file of somebody else's lies.
        foreach ($d in 'bin', 'share', 'share\phyzome') {
            $p = Join-Path $to $d
            if (Is-Link $p) { No "$p is a link to somewhere else; nothing was written. Take another folder, or the one it leads to" }
            if ((Lies $p) -and -not (Test-Path -LiteralPath $p -PathType Container)) { No "$p is there and is no folder; nothing was written. Take another folder" }
        }
        if (Lies $list) {
            $lines = if ((Is-Link $list) -or -not (Test-Path -LiteralPath $list -PathType Leaf)) { @() } else { [IO.File]::ReadAllLines($list) }
            if ($lines.Count -eq 0 -or ($lines | Where-Object { $_ -cnotmatch '^[0-9a-f]{64}  (bin/phyzome\.exe|share/phyzome/(LICENCES\.txt|SKILL\.md|remove\.ps1))$' })) { No "$list is there and is not the list of a phyzome; nothing was written. Take another folder" }
        }
        if ($Remove) {
            if (-not (Lies $list)) { No "no phyzome of ours is in ${to}: $list is not there" }
            $left = $false
            # Only these, whatever the list says.
            foreach ($n in $names) {
                if (Ours $n) { try { [IO.File]::Delete((At $n)) } catch { $left = $true; "left, it is running or held: $(At $n)" } }
                elseif (Lies (At $n)) { $left = $true; "left alone, it was changed since: $(At $n)" }
            }
            foreach ($d in 'bin', 'share\phyzome') { if (Lies (Join-Path $to $d)) { Get-ChildItem -LiteralPath (Join-Path $to $d) -Force -File | Where-Object { $_.Name -match '^\.phyzome-(new|old)-' } | ForEach-Object { try { $_.Delete() } catch { } } } }
            if (-not $left) { [IO.File]::Delete($list) }
            # A folder goes only when nothing is in it.
            foreach ($d in 'share\phyzome', 'share', 'bin') { try { [IO.Directory]::Delete((Join-Path $to $d)) } catch { } }
            if ($left) { No "not all of phyzome could be taken out of $to, see above" }
            "ok: phyzome is out of $to. Your songs lie where you made them and are as they were"
            return
        }
        if (-not $From) { $From = Split-Path $file }
        foreach ($f in 'phyzome.exe', 'LICENCES.txt', 'SKILL.md', 'install.ps1') { if (-not (Test-Path -LiteralPath (Join-Path $From $f) -PathType Leaf)) { No "$(Join-Path $From $f) is missing: this folder is not whole" } }
        foreach ($n in $names) { if ((Lies (At $n)) -and -not (Ours $n)) { No "$(At $n) is there already and is not ours, or was changed since; nothing was written. Take another folder" } }
        if (-not [Environment]::Is64BitOperatingSystem -or [Environment]::OSVersion.Version.Major -lt 10) { No 'phyzome needs Windows 10 or 11, 64 bit; nothing was written' }
        $exe = Join-Path $From 'phyzome.exe'
        if (Get-Item -LiteralPath $exe -Stream Zone.Identifier -ErrorAction SilentlyContinue) {
            No "Windows has marked this phyzome.exe as coming from the internet, and may stop it. Nothing was written. Either fetch it with the install line, which leaves no mark, or, if you trust where it came from, take the mark off yourself: Unblock-File -LiteralPath '$($exe.Replace("'", "''"))'"
        }
        $ErrorActionPreference = 'Continue'
        $said = try { & $exe --version 2>$null } catch { }
        $ended = $LASTEXITCODE; $ErrorActionPreference = 'Stop'
        $now = $said | Where-Object { $_ -match '^ok: ' } | Select-Object -First 1
        if (-not $now -or $ended -ne 0) {
            if ($ended -eq -1073741795) { No 'phyzome needs a processor with AVX2 (Intel since 2013, AMD since 2015), and this one has none; nothing was written' }
            No "this phyzome does not run on this computer ($ended); nothing was written. If an antivirus program has stopped it, it says so itself"
        }
        $now = $now.Substring(4)
        $was = Lies $list
        $part = ".phyzome-new-$PID"
        $bin = Join-Path $to 'bin'
        try {
            [void][IO.Directory]::CreateDirectory($bin); [void][IO.Directory]::CreateDirectory($own)
            # What an installing that was killed half way left behind.
            foreach ($d in $bin, $own) { Get-ChildItem -LiteralPath $d -Force -File | Where-Object { $_.Name -match '^\.phyzome-(new|old)-' } | ForEach-Object { try { $_.Delete() } catch { } } }
            # Each file lies whole beside its place before it gets its name.
            [IO.File]::Copy($exe, "$bin\$part")
            [IO.File]::Copy((Join-Path $From 'LICENCES.txt'), "$own\$part.l")
            [IO.File]::Copy((Join-Path $From 'SKILL.md'), "$own\$part.s")
            [IO.File]::Copy((Join-Path $From 'install.ps1'), "$own\$part.r")
        } catch { No "$to may not be written ($($_.Exception.GetBaseException().Message)); nothing of phyzome was. Take a folder of your own, such as $env:LOCALAPPDATA\Programs\phyzome" }
        $new = "$(Sum "$bin\$part")  bin/phyzome.exe", "$(Sum "$own\$part.l")  share/phyzome/LICENCES.txt", "$(Sum "$own\$part.s")  share/phyzome/SKILL.md", "$(Sum "$own\$part.r")  share/phyzome/remove.ps1"
        # Between two versions both lists count.
        $both = if ($was) { @([IO.File]::ReadAllLines($list)) + $new } else { $new }
        [IO.File]::WriteAllText("$own\$part.g", ($both -join "`n") + "`n"); Put "$own\$part.g" 'share/phyzome/files.txt'
        Put "$own\$part.l" 'share/phyzome/LICENCES.txt'; Put "$own\$part.s" 'share/phyzome/SKILL.md'; Put "$own\$part.r" 'share/phyzome/remove.ps1'; Put "$bin\$part" 'bin/phyzome.exe'
        [IO.File]::WriteAllText("$own\$part.f", ($new -join "`n") + "`n"); Put "$own\$part.f" 'share/phyzome/files.txt'
        if ($was) { "ok: phyzome in $to is brought up to date: $now" } else { "ok: $now is in $bin" }
        "try: & '$($bin.Replace("'", "''"))\phyzome.exe' help"
        $found = Get-Command phyzome -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found -and $found.Path -ne "$bin\phyzome.exe") { "CAREFUL: whoever types phyzome does not get this one but $($found.Path)" }
        elseif (-not $found) {
            "to call it by its name alone in this window: `$env:Path = '$($bin.Replace("'", "''"));' + `$env:Path"
            "and in every new one: open Start, type `"environment variables for your account`", and add this to Path: $bin"
        }
        "for an AI agent: give it $own\SKILL.md, or tell it to begin with: phyzome guide song"
        "to take it away: powershell -ExecutionPolicy Bypass -File `"$own\remove.ps1`""
        $global:LASTEXITCODE = 0
    } catch {
        $why = if ($_.Exception -is [OperationCanceledException]) { $_.Exception.Message } else { "$($_.Exception.GetBaseException().Message)  ($($_.InvocationInfo.ScriptLineNumber))" }
        [Console]::Error.WriteLine("no: $why")
        $global:LASTEXITCODE = 1
    } finally {
        if ($part) { foreach ($p in "$bin\$part", "$own\$part.l", "$own\$part.s", "$own\$part.r", "$own\$part.g", "$own\$part.f") { try { [IO.File]::Delete($p) } catch { } } }
    }
} $Folder ([bool]$Remove) $From $file
# Only a script that was started as a file may end the window's program.
if ($file) { exit $global:LASTEXITCODE }
