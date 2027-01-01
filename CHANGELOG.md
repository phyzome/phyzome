# What is new

The newest version stands at the top. Your songs keep their sound from one version to the next: that is tested for every release, to the last bit.

## 1.1.0, January 2027

If you have 1.0.0, please take this one: it mends two serious faults.

**Mended**

- **A mistyped path could make `phyzome` run on for ever,** without a word, until you stopped it. Now it says at once what is wrong. Studio could hang in the same way when you saved a sound for sharing, and when it brought back a recording after a crash.
- **A song with a missing recording could use up the memory of your computer.** PHYZOME looked for the lost one in all the others and read them whole, again and again. Now it takes a short look at each.
- **On a web page, a very large headline on a strong red could flash more than three times a second** when its movement was changed again and again while the music played. That can be dangerous for people with photosensitive epilepsy. Now it stays at two. If your page uses `phyzome.js`, please take the new file.
- Half copies of recordings, left behind when a program was stopped, are cleared away when the next recording comes in.
- A broken sound file, and a file that lies in the way of the versions of a song, are called by their name.

**New**

- **The command line runs on Linux,** on computers with an Intel, AMD or ARM chip. It makes the same sound as on a Mac, to the last bit. Studio and the plugin are still for the Mac only.
- **The command line runs on Windows 10 and 11, as a beta,** with the same sound. It is not signed, so Windows may warn you or refuse it, and nobody has tried it on a PC of their own yet: [what to know](core/docs/ON-WINDOWS.md).
- Before a song of half an hour or more is worked out, `phyzome` says how much memory and room that takes.

**Faster and smaller**

- All parts are built with a newer version of the language they are written in. In our measurements a song took 4 to 9 percent less work, and about half of the memory.
- The command line is an eighth smaller, and so is the part of the web SDK that makes the sound.

Studio is 1.1.0 too, and stays a beta. The plugin is 0.2.0, a beta as well.

## 1.0.0, December 2026

The first version.
