# Fetches phyzome for Windows, checks that every byte is the one that was published, and installs it into a folder of yours.
#   irm @ADDRESS@/install.ps1 | iex                                       into %LOCALAPPDATA%\Programs\phyzome
#   & ([scriptblock]::Create((irm @ADDRESS@/install.ps1))) FOLDER         into FOLDER
# On the web this file is called `install.ps1`. The program it fetches lies at an address with its number, and never changes there.
# No password and no administrator is asked for, no setting of Windows is changed, and nothing is written outside that folder.
# To take it away: powershell -ExecutionPolicy Bypass -File FOLDER\share\phyzome\remove.ps1
# All of it stands in one block, so that a script that arrives only in part does nothing.
& {
    param([string]$Folder)
    $ErrorActionPreference = 'Stop'
    # The bar of PowerShell 5.1 makes a download many times slower.
    $ProgressPreference = 'SilentlyContinue'
    $from = '@FILES@'; $name = '@NAME@'; $sum = '@SUM@'
    function Say-No($why) { [Console]::Error.WriteLine("no: $why"); $global:LASTEXITCODE = 1 }
    if (-not $Folder) {
        if (-not $env:LOCALAPPDATA) { return Say-No 'there is no folder for programs of yours; say where to put it, as the first lines of this script show' }
        $Folder = Join-Path $env:LOCALAPPDATA 'Programs\phyzome'
    }
    if ([Environment]::OSVersion.Platform -ne 'Win32NT') { return Say-No 'this line is for Windows; on a Mac or Linux: curl -fsSL @ADDRESS@/install | sh' }
    $room = Join-Path ([IO.Path]::GetTempPath()) "phyzome.$([IO.Path]::GetRandomFileName())"
    try {
        [void][IO.Directory]::CreateDirectory($room)
        # An older Windows 10 does not begin with this by itself.
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        try { Invoke-WebRequest -UseBasicParsing -Uri "$from/$name.zip" -OutFile "$room\it.zip" } catch { return Say-No "$from/$name.zip could not be fetched ($($_.Exception.Message)); nothing was installed" }
        if ((Get-FileHash -LiteralPath "$room\it.zip" -Algorithm SHA256).Hash -ne $sum) { return Say-No 'what arrived is not what was published, or only a part of it; nothing was installed. Try again later' }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory("$room\it.zip", $room)
        # Read and not started as a file: Windows starts no script files before somebody has allowed it.
        & ([scriptblock]::Create([IO.File]::ReadAllText("$room\$name\install.ps1"))) -Folder $Folder -From "$room\$name"
    } catch { Say-No $_.Exception.GetBaseException().Message }
    finally { try { [IO.Directory]::Delete($room, $true) } catch { } }
} @args
