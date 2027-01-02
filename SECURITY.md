# Security

Only the newest version gets mended.

**Tell us in private,** through "Report a vulnerability" under the Security tab of this repository, not in an open issue. Say what can happen, how to see it, and which version, computer and system you have; for the web SDK, which browser and device.

What matters most here:

- **Command line and Studio:** a song folder, a sound, a `.phyzome` file or a recording from a stranger that makes them write outside the song's folder, read what it was not asked to read, or run something; a lost or damaged song or take; an input that is open without being shown; `install.sh` or `install.ps1` touching a file that is not its own. Neither program opens a network connection. A folder that is itself a link is opened as the folder it leads to.
- **Command line on Windows, a beta:** all of this, and a song that is not whole after the program was ended in the middle, a name such as `aux` or `a:b` that gets past it, or a path that leads elsewhere than on a Mac. The program is not signed, so Windows cannot tell you who made it. The install line compares what it fetched with the sum that was published and installs nothing else; for an archive you fetched yourself, compare `Get-FileHash FILE` with `SHA256SUMS-windows` beside it. What is promised when the power goes, and what is not, is in [On Windows](core/docs/ON-WINDOWS.md#when-the-program-is-ended-or-the-power-goes).
- **Plugin:** a sound or a project from a stranger that does any of this inside a music program, stops it, or comes out louder than the plugin's limit.
- **Web SDK:** a song file from a stranger that runs code in the page or reads from it; flashing above three a second; sound without a press. `phyzome.js` sends nothing anywhere: it fetches only itself, `phyzome.wasm` and `phyzome-real.bin` beside it, and the song or sound file the page names.
