# What Studio has from others

**In this source: nothing.** The code in the language, C and Objective-C was written for PHYZOME. So were the icons, the pictures of the manual, the songs and the sounds of the tests. There is no font here: the window asks the Mac for Avenir Next, Helvetica Neue or SF Pro by name. There is no recording and no measured room or speaker.

**In the finished program: parts of the language and of its packages.** The compiler puts them in.

| What | Licence | Text |
|---|---|---|
| Blood 0.0.29: its runtime, standard library, and the packages `ui`, `ui.tokens`, `image`, `motion`, `color`, `gpu`, `abi` and those under `ui`; copyright (c) 2026 Anomaly | MIT | `core/command/licences/language.txt` |
| What Blood took from others, for `image` parts of image-rs among them | MIT, Apache-2.0, BSD and others, as named there | `core/command/licences/language-third-party.md` |
| Unicode data, copyright (c) 1991-2026 Unicode, Inc. | Unicode License V3 | `core/command/licences/unicode.txt` |

The packages have no licence file of their own; the one of their repository covers them.

Whoever passes the app on passes these texts on with it. `studio/scripts/make-app.sh` puts them into the app, in `Contents/Resources/Licences`.

**Of the Mac, used and not passed on:** AppKit, QuartzCore, UniformTypeIdentifiers, AVFoundation, AudioToolbox, CoreAudio, CoreFoundation, and the fonts named above.

**The two MP3 files** in `tests/studio/sound-files` are calculated tones, made with a free encoder. No code of it is here.

Loudness is measured as ITU-R BS.1770 describes. The methods of the engine: [core](../core/THIRD-PARTY-NOTICES.md).
