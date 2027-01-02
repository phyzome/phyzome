# What the plugin has from others

**In this source: the licence text in `vst3/licences.txt`, and no code.** No library is copied in, and no script here fetches one.

Beside it a logo of Steinberg's, `pictures/vst-compatible.png`. It is not under our licence; their guidelines say how it may be shown.

**In both finished plugins: parts of the language the engine is written in.** Its compiler puts its runtime and the used parts of its standard library into `engine.dylib`.

| What | Licence | Text |
|---|---|---|
| Blood 0.0.29, and seven functions of 0.0.19 in `core/lanes/src/numbers.blood`, copyright (c) 2026 Anomaly | MIT | `core/command/licences/language.txt` |
| What Blood took from others, all of it, whether used here or not | MIT, Apache-2.0, BSD and others, as named there | `core/command/licences/language-third-party.md` |
| Unicode data, copyright (c) 1991-2026 Unicode, Inc. | Unicode License V3 | `core/command/licences/unicode.txt` |
| The way the real drums are kept, learned from blood-sound, copyright (c) 2026 Anomaly; no code of it | MIT | `core/command/licences/drums.txt` |
| How the guitars and the violin are kept and measured, learned from blood-sound, copyright (c) 2026 Anomaly; no code of it. Data sets they were measured from or compared with, each named there | MIT; CC BY 4.0, CC BY 3.0, CC0 1.0 | `core/command/licences/strings.txt` |

**In the VST® 3 plugin only: headers of Steinberg's VST 3 SDK 3.8.1**, copyright (c) 2026, Steinberg Media Technologies GmbH, under the MIT licence. Its text is `vst3/licences.txt`. Of the kit, `pluginterfaces` goes into the plugin; `base` and `public.sdk` are used for Steinberg's validator in our tests and are not passed on.

<img src="pictures/vst-compatible.png" width="170" alt="VST Compatible, Steinberg's logo">

VST is a registered trademark of Steinberg Media Technologies GmbH.

Whoever passes a plugin on passes these texts on with it. `scripts/build.sh` puts them into it, in `Contents/Resources/Licences`, and the one of the kit into `Contents/Resources`.

**Of the Mac, used and not passed on:** AppKit, AudioToolbox, CoreAudioKit, QuartzCore, Accelerate, UniformTypeIdentifiers.
