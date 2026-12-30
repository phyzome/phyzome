# PHYZOME

PHYZOME makes music from songs that are kept as text. The sound is calculated: there is no recording in it.

| Folder | What it is | Needs |
|---|---|---|
| [core](core/README.md) | The engine, and `phyzome`, its command line, made for AI agents and usable by hand | the compiler, nothing else |
| [studio](studio/README.md) | PHYZOME Studio: the window for macOS, with playing live and recording | `core`, and the language's package for windows |
| [sounds](sounds/README.md) | The ready sounds, as text, given to everybody (CC0 1.0) | nothing |

`core` never needs `studio`, and `sounds` needs neither. Each folder says how it is built and tested.

Only for Macs with an Apple chip and macOS 15 or newer.

## Licence

Everything but the sounds is under the [Apache License 2.0](LICENSE). The name PHYZOME, the flower with the smile and the icon are not part of it: a changed version needs a name and a picture of its own, see [TRADEMARKS.md](TRADEMARKS.md). What you make with PHYZOME is yours. What is from others: [core](core/THIRD-PARTY-NOTICES.md), [studio](studio/THIRD-PARTY-NOTICES.md).

Before you send a change: [CONTRIBUTING.md](CONTRIBUTING.md). Something that could harm somebody: [SECURITY.md](SECURITY.md).
