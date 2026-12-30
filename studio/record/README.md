# One take

Somebody sings to the song, and the take comes to lie in its line, on the frame it was sung to. **There is no microphone here.** The card is made up (`MadeCard`): it gives back what went out, some frames late. No input is opened and no permission is asked for.

| file | what it does |
|---|---|
| `card.blood` | what the rest knows of a card: its name, inputs, rate and delay, and one call for each block. The made-up card, and the rules for a real one |
| `queue.blood` | the ring of ten seconds between the card's call and the writing thread, the number of the run and its clock |
| `run.blood` | the file that grows |
| `paper.blood`, `seen.blood` | its paper and the files on the disk; a file that is held while it is put away |
| `finish.blood`, `into_song.blood` | its end, and the way into the song |
| `lying.blood`, `take_up.blood` | what was left behind, and taking it up |
| `place.blood` | the changes that put a take into a song |
| `c/drive.c` | what the disk has free; that the system forgets what lies in memory of a file |

`stage.start` and `stage.fill_and_hear` in `stage` join it to the engine.

## The rule

Nothing sung is deleted, cut off, replaced or called good without the person being told, and what they are told is true.

## In which order

1. `may_take`: would this song take it? Asked before anybody sings.
2. `begin`: 500 MB are free, and beside the other recordings of the song there is memory for ten seconds at least. `hook.take.json`, the paper, is on the disk with all the song will have to say, and is locked. Then `hook.part.wav`, empty but readable.
3. `Queue.start`. The card's call copies each block into the ring. It takes no memory, waits for nothing and touches no file.
4. `Run.turn`, several times a second: the sound goes into the file as 24 bits. Once a second the sound is on the disk first, and then the head of the file says how long it is. All of it also stays in memory. A write that fails is tried again each time, for ten seconds.
5. `Run.finish`: the length; the file is read back from the disk itself and what is wrong is written again, twice at most, and then once into another file. The paper learns the name and the sum of the take, and then the file gets that name.
6. The song: recording, session, take and piece in one step, for the song as it is by then. Last the paper goes, once the disk has confirmed the song. Who saves decides which way:

| | the host saves the song itself (Studio) | the host does not |
|---|---|---|
| the step | `Done.step(song)` answers with the changes, named "Take recorded", and what has to be said. It holds for this song only | `Done.into_song(file)` |
| the save | the host's own, as one step, so its Undo takes the whole take back | here, through `one/versions` |
| the paper goes | with `Done.saved(file)`, which the host calls once its save is on the disk | by itself |
| it did not work | `Done.not_saved()` | `Kept.note` says so |

On the host's way nothing here writes the song or its versions. `saved` reads the song. It is true only if the song names the take, the take's file lies in the folder where that song looks for it, its piece is in a line (unless its line takes none), and the disk confirms it. Otherwise the paper stays and the take is offered again: `take_up`, and a new `step` from the song as it is by then.

**One step, one song.** If the song has changed since a step was made, also by the step of another take, the step has to be asked again from the changed song. Two steps from the same song would each write the line, and only the second take would be heard. Then `saved` is false for the first; `left` says that it is in the song but in no line, and which take it would push aside; its new step has only the piece and says that too. The same holds if somebody sings over a take before its `saved`.

A take is known by the name of its file and its sum. One whose save had worked before the program ended is not offered again, and `step` has no changes for it. If the save had not worked, or was taken back before `saved` was called, the take is offered.

If no file is right at the end, `finish` answers `Unfinished`: why, how many seconds from where on are missing, and the whole take still in memory. `again` tries once more; `lies` lets it lie. If the song or its folder was renamed while somebody sang, that is what is said, and not that something is damaged. A disk that was pulled out is not called a renamed song. When it is back, `again` opens the paper and the file once more and writes all of it, also if the disk went before a single byte was there. The file may have its name already or not yet; it is written over only if all that is in it was sung in this take, to the byte. If it is gone or holds anything else, it stays and the sound goes into another one. If only the last line of the paper is torn, that line goes. A paper that another program holds is asked for three times within half a second. If the song has the very same sound by then, that is said and nothing is added. If the paper is gone or is not that of this take, what lies there stays, and the take gets a new paper and file under a free name: one that the song does not have, and of which nothing lies in the folder. An older, shorter file of the same singing is then offered at the next start, and `left` says that it is the beginning of the one that the song has. If that fails too, it is said that what is not on the disk is lost when the program closes. If the file is damaged and there is no room for another one, both are said. If the disk is full, it says so, under which name the take is kept, and that it can be brought in once there is room. If the folder is gone, the disk was pulled out or the folder has a new name: that is said too, and `again` works once it is back. While the program runs, a file is deleted only if it is the very one that was made here, never by its name alone.

## How a take ends without a person

The disk was nearly full, or could not write for ten seconds; the program or the disk stood still for more than ten seconds; the card gave nothing for two seconds, or left something out; the take is as long as the memory allows beside the other recordings, or as a file that can be read back in (1 GiB, half an hour in two channels at 96 kHz); there is no song in the player, or the player was closed. Each time it ends right before that and is kept, and `Kept.note` says why.

## What is offered after a stop

**The host calls `left` at every start. Otherwise nobody hears of a take that survived a killed program.**

| the host calls | when | what it does to the folder |
|---|---|---|
| `left` | at every start | nothing: it reads, and a folder one may only read is enough. It lists what is in no song and not being sung |
| `tidy` | after it has shown what `left` said | takes away the paper of a take that the song has for good, and the paper and the empty file of one that never had a sound. Never a file with sound. Answers with the names of papers and growing files that still lie there |
| `unclear` | when it wants to show that | nothing: it reads. The growing files of which nobody can say what became of them, for something beside them cannot be read, and how many seconds of sound can be read in each; also those that `forget` was said of |
| `take_up`, then `step` and `saved`, or `into_song`, or `let_lie` | when the person wants the take, or does not want it | see below |
| `forget` | when the person does not want to be asked again about one that cannot be taken up | takes away its paper and an empty file if they are ours; everything else stays and is put away. False if there is a sound that can be taken up, or if the song or the folder itself cannot be read |

**What could not be read is not taken for empty.** Whoever reads here gets one of three answers: what is in it, not there, or could not be read. As long as something of a take could not be read, `left` says that and the name of the file, `tidy` leaves the take alone, `take_up` refuses, and nothing goes; the next time may be better. `forget` stops the question for as long as that file cannot be read, and then it comes again; it deletes nothing here. How much sound can be read all the same is said with it, and under which name it lies; after `forget`, `unclear` still says it. If the folder cannot be read, `left` answers with one entry without a name that says so. A folder or a link under one of the names is none of ours, and that is known without reading it.

A neighbour that cannot be read (`hook.again_1.part.wav`, `hook.put_away.json`) does not lock out a good take. The take comes in if it is surely not in the song already: a finished one, or one whose head tells of every byte, is looked for in the song by its sum; for any other, a growing file beside it says nothing, but a paper might be the word that a copy was brought in, and then only `forget` is left. The neighbour stays and is named, and what turns out later to belong to the same sound is not asked about.

**Files that are found are only read.** `take_up` leaves a finished take as it is. Of one that was still growing it writes everything into a new file, reads that back and gives it its name, with a new paper; so it needs room for a second copy, and says so if there is none. `hook.again_1.take.json` is the paper of such a copy.

What was found goes only if it is surely ours, by what is in it: every line of a paper is as it is written here; an empty file has the head of a beginning take and nothing else. **The one place where a file with sound goes is a take that was taken up:** the old growing file, after the new one was read back and is right and the disk has confirmed the song, and only if its paper is ours and its head tells of every byte in it. After a killed program the head is usually up to a second behind, so the old file usually stays, and the note says so. Files are deleted by name, right after a look at what lies there; somebody who puts another file there in that very moment loses it. The system's library offers no better way.

What stays and is not to be asked about again is *put away*: `hook.put_away.json` holds the sums of its paper and its growing file. `take_up` does not write a second copy of what was put away or of what the song has. The same name with another content is asked about. When the files are gone, `tidy` takes this one away too, and also one whose writing was stopped before it had its name; not one that somebody is still making, for that is locked. A name in a paper only says where to look: it proves nothing, and never leads out of the folder or through a link.

- The length is that of the file, in whole samples, not what its head says. What the disk had not confirmed is told as perhaps damaged.
- A file counts as the finished take only if its sum is the one in the paper. Another file of that name is never taken for it.
- A finished take whose paper is too old or damaged is offered as it lies there, with that said. If more than one file can be it, those of the song counted too, all are named and none is taken for it. If its paper is gone, nobody is asked at each start; `lying` names all such files, and `take_up` takes one by its name.
- If a paper names another growing file, and what lies there is not ours, the first one counts if it is. The other stays and is named.
- A growing file without a paper, or with one that makes no sense, is offered as one nothing is known of. It comes into the song unheard. With a damaged head the paper says how it was recorded; without either it is told, and stays where it is.
- What the disk gave back wrong stays marked: in the paper, in the note, and in the song as the note of the take.
- If the folder has no sound of a take, that is told until `tidy` or `forget`. If its file has gone, that is told until `forget`.

## From another thread

`finish`, `again`, `saved` and `into_song` may run on a thread of their own while the window goes on: a `Run` or a `Done` goes there and back through a channel, and belongs to one thread at a time. Meanwhile the window may call `left`, `tidy`, `forget` and `take_up`, and begin and finish another take of the same name. The lock of a paper (`flock`) belongs to the opened file and not to the program, so it holds between two threads as between two programs, and nobody who only looked takes it away. Tried with real files, 24 rounds, the second call each time a little later: `record/src/record_tests.blood`, the last two tests.

What the host must not do meanwhile:

- **Save or undo the song during `saved`.** It reads the song once. If the take is undone after that, its paper goes all the same: its file stays in the folder and nobody is asked about it, but `lying` names it and Redo has it back.
- Rename the song or its folder during `finish`. Nothing is lost; it is said, and `again` works under the old name.
- Make two steps from the same song, on whichever thread (see above).

## What `Kept.note` and `Step.note` say

Why it ended; what may be missing or damaged; that the disk did not confirm the song; that the session has another delay than the card says now, and by how much the take may be off (the session keeps its own); and why it is not heard, or not all of it: the part is gone, locked, muted, in a muted group or plays another line, a chosen piece lies there, it lies after the end of the song, or the recordings need too much memory. An empty note means that nothing is to be said.

## A card at another rate

The engine works at 48 kHz. `fill_and_hear` brings the song to the rate of the card on its way out, on the card's own count of frames, so nothing drifts (`one/takes/src/out.blood`); `count_in` counts in frames of the card. Tried at 32, 44.1, 48, 88.2, 96 and 192 kHz. The file keeps the rate of the card.

## While somebody sings

A song with parts that sound late (`push`, `retune` and others) needs a moment to get to the beginning of a take, a few thousandths of a second in the songs tried. Until it is there it is quiet, the clicks have not begun and nothing that comes in is of the take. `stage` guesses no delay: it asks the player frame by frame where it is (`Song.place`), and the first frame from the new place is the first of the take. If the song is not there after three tries of half a second, the run ends and says so.

The song stands still for them: another song, a jump and a loop wait in the door, and are done with the first block after the take. What an agent changes is saved at once all the same. The take keeps the tempo it was sung to, and its beat holds at any other. A loop the song had is over with the take.

A piece that a person has chosen among takes (`"who":"person"`) stays, and the take leaves its place free; any other piece gives way under it. **Moving a piece or cutting its ends is no such choice and must not write `who`.** `moved` and `trimmed` give the changes for both, without it: such a piece gives way when it is sung again. What lay there stays, as file and as entry, and Undo brings the piece back. A host that writes `who` by itself when somebody moves a block gets a hole in the new take instead.

## The level of a session

`Want.level` is the peak of "Play your hardest", -30 to 0 dB, and `Want.level_from` the recording it was measured on, or `Want.name` for this take itself. Both may be left out. They stand in the paper and in the new session, so a take picked up after a stop has the same gain in front as while it was played. If the recording in `level_from` is no longer in the song, or the level is out of its bounds, the take comes in without it and the note says so. The note also says it when the session of the song has another level than the take was played with. The engine takes `level_from` from the strip on.

A session the song has is never written anew, and pieces keep what they say beyond what is known here.

In a song with one and with several late parts, at 48 and 44.1 kHz, the pulses of a take lay on their beat after a start, a jump, a turn of the loop and another tempo (`stage/src/beat_tests.blood`). These four were tried when the take was played, for while somebody sings a jump, a loop and another tempo wait.

## For the real card

- No input is ever chosen by itself, also not after the one in use has gone.
- A missing permission or card is said before anybody sings (`Trouble`).
- Nobody hears themselves through the engine here. Whoever does one day begins low each time, comes up slowly, and has a ceiling of their own that no slider moves.
- The clock belongs to the run: 0 until the card's call has begun it.
- With microphone and headphones on two devices a take runs away from the song, about 12 ms in four minutes. The host says `Run.runs(longer)` in every round and once before `finish` (`input.tells_clocks` does both sums); the paper knows it from ten seconds on, the song gets it as `longer` of the recording. Under ten seconds of measuring it stays 1. For takes from before that, `rights(song, path)` gives the changes from the `.clocks.json` beside them: one step, and Undo takes it back.
- An unknown delay is written as `late_ms` 0 with `late_from` "unknown". Measuring it is not built.

## Known limits

- `left` holds the paper of each take for a moment to see whether somebody sings. A `take_up` in that very moment hears that the take is still being sung; asked again it works.
- On a disk without second names (exFAT) `folder.named` looks whether the name is free and then renames, and that replaces: a file that somebody puts there in this very moment is lost. The Mac could rename without replacing (`renamex_np` with `RENAME_EXCL`), but its exFAT says that it does not offer that, and refuses it. On APFS second names are used, and nothing can be replaced.
- Another disk of the same name, with a folder at the same place, is not told from the one that was pulled out: the take would come into that folder under a free name. Nothing there is replaced.
- A file that was being made when the program stopped, and has no name yet (`.123-456-hook.take.json`), stays. `tidy` takes only the one for what was put away.
- The sound of a take is in memory until it was read back: 9 MB a minute for one channel at 48 kHz.
- What lies in the ring or only in memory when the program stops is lost: a fraction of a second, or as long as the disk refused to write.
- The engine works out 16 frames at a time, so a jump is heard up to 15 frames late if a block ends between them; 7 were measured. That is a matter of `one`. For the beginning of a take `stage` plays that rest away first, so the take is exact.
- If another song takes over in the 4 ms before a turn of the loop, and a recording without a fade is cut off exactly there, the level drops for up to 4 ms. That too is a matter of `one`.
- A session's delay is rounded to a whole frame at 48 kHz: at most half a frame, 0.01 ms.

