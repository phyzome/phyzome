# Links what for-windows.sh made, on Windows:  link-windows.ps1 FOLDER OUT.exe
# Needs clang with lld and the Visual Studio Build Tools, as Blood itself does.
param([Parameter(Mandatory)][string]$Folder, [Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = 'Stop'
$clang = if ($env:CLANG) { $env:CLANG } elseif (Get-Command clang.exe -ErrorAction SilentlyContinue) { 'clang.exe' } else { 'C:\Program Files\LLVM\bin\clang.exe' }
$objects = @(Get-ChildItem -LiteralPath "$Folder\o" -File | Sort-Object Name | ForEach-Object { '"' + $_.FullName.Replace('\', '/') + '"' })
if ($objects.Count -eq 0) { throw "nothing to link in $Folder" }
$list = Join-Path $Folder 'objects.rsp'
[System.IO.File]::WriteAllText($list, (($objects -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
# What blood 0.0.29 writes into its own bootstrap.ps1, but for one thing: the small library VCRUNTIME140.dll goes into the program, for a new Windows
# does not have it and would not start the program. What else it needs, every Windows 10 and 11 has.
& $clang --target=x86_64-pc-windows-msvc -fms-runtime-lib=dll -fuse-ld=lld '-Wl,/Brepro' '-Wl,/NODEFAULTLIB:msvcrt' '-Wl,/NODEFAULTLIB:vcruntime' '-Wl,/NODEFAULTLIB:libucrt' `
  '-Wl,/STACK:8388608' '-Wl,/OPT:REF' '-Wl,/OPT:SAFEICF' '-Wl,/DEBUG:NONE' "@$list" -lkernel32 -lsynchronization -lbcrypt -lws2_32 -llegacy_stdio_definitions -llibcmt -lucrt -llibvcruntime -o $Out
if ($LASTEXITCODE -ne 0) { throw "not linked ($LASTEXITCODE)" }
$bytes = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Out)))
$needs = [regex]::Matches($bytes, '[A-Za-z0-9_-]+\.dll', 'IgnoreCase') | ForEach-Object { $_.Value.ToLowerInvariant() } | Sort-Object -Unique
"needs: $($needs -join ', ')"
# dbghelp.dll is asked for by name only when the program breaks down, from the folder of Windows itself, and may be missing.
$more = $needs | Where-Object { $_ -notmatch '^(kernel32|bcrypt|ws2_32|ntdll|advapi32|dbghelp|api-ms-win-(core|crt)-[a-z0-9-]+)\.dll$' }
if ($more) { throw "a new Windows may not have: $($more -join ', ')" }
