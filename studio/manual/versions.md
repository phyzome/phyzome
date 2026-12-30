# Earlier versions of a song

Studio keeps every version of your song. You do not have to do anything. Cmd S keeps the song as it is now as a version that stands first in the list; Shift Cmd S gives it a name.

Beside `song.json` there is a folder called `song versions`. Each time the song is saved, the new version goes into this folder first, and then into the song. Changes made by an agent or another program are kept too, and so are Undo and Redo. Studio never removes a version.

If another program writes the song twice within a tenth of a second, only the second is kept: Studio looks ten times a second.

To open an earlier version choose **File**, **Versions**. Those you saved with Cmd S or gave a name stand first, the last 20 steps below them. The song is then as it was, its version's name stands before the song's in the window, and it has a tick in the menu. The song from before is kept: one Undo brings it back. If another program changed the song while your steps waited to be written, and they do not fit into its song, they are in the menu as well, with "not saved: another program changed the song" behind them; choose one to get it back.

Press Cmd Z to go back, step by step, also after you closed Studio and opened the song again. What one movement of your hand changed comes back with one Undo, also then.

If a version was kept but the song itself could not be written (a full disk, no right to write), Studio marks that version. Undo never goes to it, because your song never was like that.

## What is in the folder

- `versions.jsonl`: one line for each version, with the time (UTC), who made it, and what changed.
- `whole 1.json` and so on: complete copies of the song. The other lines only say what changed.
- `about these files.txt`: how to put a version together without Studio.

Keep the folder together. To rename a song use **File**, **Rename…**: takes and versions go along. If you rename `song.json` itself in the Finder, rename the folder to match. If you copy the song and want its history too, copy the folder as well and give it the matching name. A different song saved under an old song's name goes on in the old folder: move the old folder away first if you do not want that.

## Looking back

In these commands `studio` stands for the Studio program. No window opens and nothing plays.

List the versions:

    studio --versions song.json

Each line has the number, the time, who, and what was done, for example `sub: 2 notes moved`, `Tempo 140 to 150` or `growl: locked`. A line may end with:

- `(one Undo with the one before)`: one movement of the hand made both.
- `(never reached the song)`: the song could not be written then.

Write version 12 to a new file:

    studio --version 12 --out old.json song.json

It never writes over a file that is already there.

## If something goes wrong

If Studio cannot keep a version (for example, the folder cannot be written), it still saves your song and tells you in the line at the top left. If the song itself could not be saved, it says "save failed", for example because the song is write-protected or locked in the Finder. Studio tries it again by itself for as long as it is open, and your step stays in the window meanwhile. If you close Studio then, it stays open once and says why and how many steps it is about; when you close again it tries once more, and goes. If the computer stops in the middle of writing, the unfinished entry is left in the file and ignored, and the older versions stay. If a line or a whole copy is damaged later, the versions after it cannot be read until the next whole copy, at most 100.

You never have to wait for the disk: the window goes on while the song is written beside it. If the disk is slow or busy, the line at the top left says "The disk does not answer" and how many steps wait to be saved. They are written in their order as soon as it answers; until then they are only in the window, so a power cut would lose them.

If another program leaves a file that is no song, a bar says so after three seconds. Your song in the window is whole. Press Put My Song Back, or R: it is written again, and the broken file is kept beside it as `song broken.json`. A song from an early PHYZOME, which Studio no longer reads, is kept whole as `song early.json`.

After a stop in the middle of writing, a file like `song.json.1234.phyzome_tmp` can lie beside the song. It holds the step that was being saved. Studio does not remove it, because it could be the only copy; you may.

## A song from an early PHYZOME

The first PHYZOMEs wrote their songs in another way, and this Studio cannot read them. If you open one, it says that the song is from an early PHYZOME. Nothing happens to your song: the file and its versions stay as they are.

This Studio does not turn an early song into a new one.

Two commands still work for such a song: `--versions` lists its versions, and `--version 12 --out old.json` writes version 12 to a new file, just as it was. That file is an early song too.
