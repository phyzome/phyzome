# PHYZOME

[![Four flowers, each drawn from a PHYZOME sound](sounds/pictures/flowers.png)](https://phyzome.com/sounds/)

Every flower is a sound. Hear and pull them in your browser, on a phone too: https://phyzome.com/sounds/

PHYZOME makes music from songs that are kept as text. The sound is calculated: there is no recording in it, unless you record one. This repository holds all of it: one sound engine, and what is built on it.

Studio is a beta: it works, and every version of your song is kept, but some things are still rough. Please tell us what is wrong. The plugin is a beta too, and fewer people have tried it. The command line is no beta: it is 1.2. Only on Windows it is one: it is new there, and nobody has tried it on a PC of their own yet. What is new: [CHANGELOG.md](CHANGELOG.md).

**Without any code:** the finished apps for the Mac are on the web, [Studio](https://phyzome.com/studio/) and the [plugin](https://phyzome.com/plugin/); each page says how to open it the first time.

**The command line:** on a Mac with an Apple chip and macOS 15 or newer, or on Linux, type this into a terminal:

```sh
curl -fsSL https://phyzome.com/install | sh
```

On Windows 10 or 11, a beta and not signed, type this into PowerShell, and read [what Windows says to it](core/docs/ON-WINDOWS.md#what-windows-says-to-it):

```powershell
irm https://phyzome.com/install.ps1 | iex
```

**With an AI agent:** then say to it: "Run `~/.local/bin/phyzome guide song`, and make me a slow beat with a warm bass." **By hand:** copy the [first song](core/README.md#a-first-song) and hear it.

| Part | State | What it is for | Where to begin |
|---|---|---|---|
| Command line | 1.2, on Windows beta | Make songs and sounds, by an AI agent or by hand; out comes a WAV file | [core](core/README.md) |
| Studio | beta | The window: see and play a song, turn its knobs, record | [studio](studio/README.md) |
| Plugin | beta | Play these sounds in other music programs, one in each track | [plugin](plugin/README.md) |
| Web SDK | | A web page that moves to a song | [sdk](sdk/README.md) |
| Sounds | | 41 ready sounds as text, given to everybody (CC0 1.0) | [sounds](sounds/README.md) |

The engine lies in `core`, with the command line. The other parts use it from there, and `core` needs none of them. Each folder says what it needs, and how it is built and tested. Studio and the plugin are only for Macs with an Apple chip and macOS 15 or newer. The command line also runs on Linux, on arm64 and on x86_64: [which ones](core/README.md#install), and as a beta on [Windows](core/docs/ON-WINDOWS.md). The web SDK runs in a browser.

Like it, or made something with it? Say hi on X: [@phyzome](https://x.com/phyzome). Something is wrong? [Open an issue](https://github.com/phyzome/phyzome/issues).

## Licence

The code is under the [Apache License 2.0](LICENSE); the sounds, and the songs and pictures of the web SDK, are free for everybody (CC0 1.0). The name PHYZOME, the flower with the smile and the icon are not part of it: a changed version needs a name and a picture of its own, see [TRADEMARKS.md](TRADEMARKS.md). What you make with PHYZOME is yours. What is from others: [core](core/THIRD-PARTY-NOTICES.md), [studio](studio/THIRD-PARTY-NOTICES.md), [plugin](plugin/THIRD-PARTY-NOTICES.md), [sdk](sdk/THIRD-PARTY-NOTICES.md).

Before you send a change: [CONTRIBUTING.md](CONTRIBUTING.md). Something that could harm somebody: [SECURITY.md](SECURITY.md).

## Thanks

The real drums, the guitars and the violin learned a lot from [blood-sound](https://github.com/anomalyco/blood-sound) by Anomaly (MIT). Thank you. There is no recording in them: they are calculated from numbers that were measured from recordings which others gave away freely, and we thank them too. For the drums that is Karoryfer Samples; for the guitars, Meta Open Sound; for the wood of the violin, TinySOL by Carmine-Emanuele Cella, Daniele Ghisi, Vincent Lostanlen, Fabien Lévy, Joshua Fineberg and Yan Maresz (CC BY 4.0). Everybody else whose work helped, with every licence: [drums](core/command/licences/drums.txt), [strings](core/command/licences/strings.txt).
