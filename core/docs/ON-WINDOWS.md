# The command line on Windows

A beta, for Windows 10 and 11, 64 bit, on a PC whose processor knows AVX2 (Intel since 2013, AMD since 2015). It makes the same sound as on a Mac, to the last byte. The tests run on the machines of GitHub, which are Windows servers; until somebody has used it on a PC of their own, it stays a beta. [Ten steps](#ten-steps-on-a-real-pc) show you how to be the one.

## Install

Open PowerShell and type:

```powershell
irm https://phyzome.com/install.ps1 | iex
```

It fetches the program, checks that it is the one that was published, and puts it into `AppData\Local\Programs\phyzome` in your home folder, nothing else. No administrator and no password is asked for, and no setting of Windows is changed. It then says the line that lets you call `phyzome` by its name.

Into another folder:

```powershell
& ([scriptblock]::Create((irm https://phyzome.com/install.ps1))) C:\tools\phyzome
```

To take it away again; your songs stay:

```powershell
powershell -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\Programs\phyzome\share\phyzome\remove.ps1"
```

## What Windows says to it

The program is not signed. So:

- **Smart App Control**, which some PCs with Windows 11 have switched on, lets no unsigned program run that Microsoft does not know, wherever it came from, and has no button to allow a single one. Then phyzome does not run on that PC. You see whether it is on under Settings, Windows Security, App and browser control. Please do not switch it off for phyzome: on some versions of Windows it cannot be switched on again.
- **SmartScreen** looks at what a browser or a mail program brought. Fetch the archive with a browser and open `phyzome.exe` with a double click, and Windows stops and asks; Microsoft's words for this window are "Windows protected your PC", and the program runs only after "More info" and "Run anyway". The install line above leaves no such mark. Before or instead of it, an older window can come, "Open File - Security Warning", that says the publisher is unknown: "Run" starts the program. Started by typing its name, it ran on our machines without any window, mark or not.
- **An antivirus program** can take any new program for a bad one. Microsoft Defender found nothing in the archive and the program when we had it look at them. If yours does, tell us which one, and what it said.

## Typing a change

The lines of the guide work as they stand in PowerShell 7, in the Windows PowerShell that every PC has, and in cmd. The older two take the `"` out of a change, or leave the `'` in; phyzome sees this and reads the line as you typed it. It does so only when a change came in spoilt, and only takes what is whole JSON.

What always works, in every shell and from every program, is a file:

```
phyzome change night --from changes.json
```

It may be saved as UTF-8 or as the older PowerShell saves it. To hear a file: `start night.wav`.

## Names and folders

Both `C:\songs\night` and `C:/songs/night` are right, also with spaces and accents, on a network drive, and longer than 260 letters. phyzome itself answers with `/`. Names Windows cannot keep are refused, such as `aux`, `a:b`, or one with a point at its end.

A song, its versions and its recordings get the rights of the folder they lie in. If you gave a single `song.json` other rights than its folder, they are gone after the next change: give them to the folder.

## When the program is ended, or the power goes

Every change is first kept as a version, then the whole new song is written beside the old one, and then takes its place.

- **The program is ended in the middle, by you or by Windows:** the song is whole, the old or the new one, and every change that was answered with `ok` is in it. This is tried a thousand times in every test.
- **The power goes, on a disk of Windows itself (NTFS):** before phyzome says `ok`, it has asked Windows with `FlushFileBuffers` to bring the version, the new song, and then the song in its new place to the disk. Microsoft says of that call that it writes the file's data and what the disk keeps about the file, and has the disk empty its own memory. If Windows refuses, phyzome says that it is unsure.
- **What is not promised:** Microsoft does not write anywhere that one file takes another's place in one piece when the power goes in that very moment. And it gives a program no way to ask the same for a folder. If a song is ever not whole after that, its versions are in `song versions` beside it, and `phyzome restore` brings one back. Nobody has pulled the plug to try it.
- **On a stick or card (FAT, exFAT), and on a network drive,** there is less to rely on. Keep songs on the PC and copy them.

## What nobody has tried

- A PC of somebody's own, with Windows 10 or 11 as it is sold. The tests run on Windows Server 2025. On Windows 11 for ARM, which translates the program while it runs, the package was installed and its files had the same bytes; nothing more was tried there.
- The windows of SmartScreen and Smart App Control. What stands above about them is from Microsoft's pages.
- Hearing a file through a sound card. The bytes of the files are compared with those of a Mac; nobody has listened on Windows.
- A power cut, a stick, a card, a real network drive and a folder that OneDrive keeps in step.
- Any antivirus program but Microsoft Defender.

## Ten steps on a real PC

It takes about a quarter of an hour. Nothing of yours is touched. Write down or photograph what differs from what stands here, word for word, and every window that Windows opens by itself.

1. Settings, System, About: write down the edition and version of Windows and the name of the processor.
2. Windows Security, App and browser control: is Smart App Control there, and is it on, off or in evaluation? Change nothing. If it is on, phyzome will probably not run; go on all the same and write down what Windows says.
3. Open Start, type `powershell`, press Enter. Not as administrator. Paste `irm https://phyzome.com/install.ps1 | iex` and press Enter. It should end with lines that begin with `ok:`, `try:` and `to call it by its name`.
4. Paste the part of the line `to call it by its name` that begins with `$env:Path`. Then type `phyzome version`. It should answer `ok: phyzome` and a number.
5. Type `cd $HOME`, `mkdir phyzome-try`, `cd phyzome-try`. Then paste the [first song](../README.md#a-first-song), one line after the other. Each should answer `ok`.
6. Type `start night.wav`, with the sound turned low at first. About ten seconds of a bass and a drum: does it begin, is it clean, does it fade out at the end?
7. Open Start, type `cmd`, press Enter. Type `cd phyzome-try`, then `set "PATH=%LOCALAPPDATA%\Programs\phyzome\bin;%PATH%"`, then `phyzome change night '{"set":"bass.tone","to":400}'` and `phyzome undo night`. Both should answer `ok`.
8. Fetch the archive for Windows with your browser, from the address on the page of the release. In the Explorer, click it with the right button, take "Extract all", and open `phyzome.exe` with a double click. Which windows come, from the browser too, and what stands on their buttons? If you see "Windows protected your PC", press "More info" and say whether "Run anyway" appears. Pressed, a black window opens and closes at once: that is right, for phyzome is used by typing.
9. Click that folder with the right button and have your antivirus program look at it. Which program is it, and what does it say?
10. Back in PowerShell, paste the line from [Install](#install) that takes phyzome away. It should say `ok: phyzome is out of` and the folder. `night.wav` still plays. Then put the folder `phyzome-try` and the archive into the bin.

## Build it

On Windows nobody needs the compiler: Blood writes the program for Windows on a Mac or on Linux, and only the last step happens on Windows. This is for the Mac or Linux, and needs clang:

```sh
cd core
scripts/for-windows.sh command.main NEW_FOLDER
```

```powershell
core\scripts\link-windows.ps1 NEW_FOLDER phyzome.exe  # on Windows, with clang, lld and the Visual Studio Build Tools
core\command\windows\pack.ps1 phyzome.exe PACKAGE     # the archive, its sum, and the install line
```

The tests: `core/command/test/same_sound.py`, `together.py`, `windows.py`, and `windows-install.ps1`, which makes a user and is only for a machine that is thrown away afterwards.
