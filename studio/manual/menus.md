# The menus

The commands of Studio stand in the Mac's menus, with their keys beside them. **Settings…** is in the menu PHYZOME, see [Settings](settings.md). An item is black only if it would do something now: Quantize needs notes, Paste needs a place where it fits, and a locked track cannot be renamed. What has its own button in the window, such as the tools for notes, is not in the menus a second time. While you type a name, or hold something with the mouse, the items for the song wait. While you record, Undo and all that changes the song are grey too; New, Open and Close end the take and keep it first. Keys without Cmd are shown beside their item only so that you can learn them: they are the keys of the window.

**A click with the right button**, or with Control held, on a track, a take, a block of notes, a note or an effect picks it and opens a menu with what can be done with it. On the empty ground below the tracks the menu offers a new track, on the bar numbers what begins or ends there. The loop, the strip over the song, the tempo, the input and the Master have menus of their own.

This menu also has what is not in the menus at the top. On a volume **Volume to 0 dB**, on a pan **Pan to Middle**, on a knob **Reset Value**. On an empty place in the notes **New Note** and **Fit Notes**, on the piano **Octave Up** and **Octave Down**. On an effect **Show Effect** and **Turn Effect Off** or **Turn Effect On**. On the input **Test Input**. The menu is about the thing you opened it on, also when a new take lands meanwhile. If that thing is gone when you choose, nothing is done, and the line at the top says so.

The window carries the name of the song, in the Window menu, in the Dock and in Mission Control. It opens where it stood the last time; if that screen is gone, it comes to the one you have. A double click on the bar at its top does what you have chosen in System Settings, Desktop & Dock.

## File

| Item | Key | What it does |
| --- | --- | --- |
| New… | Cmd N | Asks for a name and a place, and makes a folder with a new song: 64 bars at 120, and no track yet |
| Open… | Cmd O | Opens the song.json of another song. A kept version is not opened, so that it stays as it is. It also opens a PHYZOME file with a sound, see below. For a song made with an early PHYZOME see [Earlier versions](versions.md) |
| Open Recent | | The songs you had open last |
| Close | Cmd W | Closes Studio. It waits until the last step is on the disk, which is mostly at once. Only if that step could not be saved, if the disk does not answer, or if a take could not be put into the song, does it stay open once and says what you would lose. Close again to go: Studio tries once more to save it, and closes either way. A copy that is still being made is waited for too. If you close again before it is finished, a folder with "(not finished)" in its name stays behind; if there is no `song.json` in it, you may throw it away. If you log out or shut down the Mac while Studio is open, macOS says that Studio stopped it: Studio closes by itself, so do it once more |
| Save | Cmd S | Keeps the song as it is now as a version of its own. The line at the top left says "Saving" until the disk has it for good, then "Saved". A song that is still called New Song, or New Song 2, first asks for its name and place |
| Name This Version… | Shift Cmd S | The same, with a name such as "first good one" |
| Versions | | The earlier versions of the song: first those you saved, by their names, then the last 20 steps, each with its time. A step that is not in the song because another program changed it at the same moment is there too, and says so. Choosing one opens it; Undo brings back the song from before. A song without any says **No Version Yet**. See [Earlier versions](versions.md) |
| Save a Copy… | | Makes a new folder with a copy of the song. You stay in this one. Its recordings go along; if one is missing, no copy is made and Studio says which |
| Bring In Audio… | | Copies sound files into the song: WAV, AIFF, MP3, M4A and what else this Mac can read. Each goes on the picked audio track at the line, else on a new one that is called as the file. Or pull them from the Finder: onto an audio track, or below the tracks for a new one. The bar says what came in, how many beats long it is, what was wrong with it, and if its name or its length points to another tempo than the song's. Studio does not stretch it. If you bring in several at once and one cannot come in, the others do, and the bar names it. One Undo takes away all that came in together |
| Export Song… | Cmd E | Makes a WAV file of the whole song. See [Send your song to a friend](send.md) and [Export Song](audio.md) |
| Rename… | | Gives the song another name, or another place on the same disk. Its takes and versions go along, and it stays open. Grey while a take runs, and for a song that has no folder of its own |
| Save Sound for Sharing… | | Writes the sound of the picked track into a PHYZOME file that you can give to somebody, see below. Also in the menu of a click with the right button on a track. Where a track has nothing to give, the item is grey and says why |
| Show in Finder | | Shows the file of the song in its folder |

In the panel of the Master, at the left, the same command is the last button.

New and Open leave the present song as soon as all of it is saved. A new song or a copy is never written over something that is there.

### A PHYZOME file

A file that ends in .phyzome holds one sound, amp, pedal or voice chain that somebody made. Open it with Open…, or with a double click in the Finder. It goes into the song that is open:

- **A sound** becomes a new track, without notes, at the end of the list.
- **An amp or a pedal** becomes a card at the end of the effects of the picked track. An amp takes the place of the amp that is there.
- **A voice chain** goes onto the picked track for recordings, in place of the voice chain there.

One Undo takes it away again. Studio first reads the whole file and tries it without letting you hear it: its example, many keys softly and hard, and its knobs. That takes a moment. If something is wrong with it, or it is far too loud, the song stays as it is and the line at the top left says why. This finds what is loud by accident; a file made to deceive can still be loud, so turn your volume down before you play a sound from somebody you do not know. A loud sound is turned down. The title and the maker are what somebody wrote; Studio only shows them. The example notes in the file do not go into the song. Who made it, and its page, are remembered in a small file beside the song, `song sounds.json`.

**Save Sound for Sharing…** writes such a file. Pick a track first.

- **A track with a sound** gives the sound with its knobs as they stand now, and up to four bars of its notes, so that others hear what it can do.
- **A track for recordings** gives its effects alone, as they are set. Your voice or your guitar is never in the file. Effects that are off are left out.
- The name you type is the name of the sound. A sound that you got from somebody else keeps its maker. Studio suggests what the sound itself is called. Your own name is not in the file, and neither are a place on this Mac and the names of your tracks.
- Whoever gets the file may use the sound freely, also in songs they sell (CC0).
- Some sounds get very loud when a knob is turned. In the file such a sound has a guard behind it, called "Keeps it from getting too loud". As you saved it, it sounds exactly as in your song; only where those knobs would make it too loud the guard takes the loudness back. A sound that is too loud as it stands is made softer in the file, and the line says by how much, for example "3 dB softer: it was too loud". In your song nothing changes.
- The volume of the track goes along, and becomes the volume of the new track. Above 0 dB it goes along only as far as the sound stays below what is too loud. The lines you drew are not in the file. Your song stays as it is.
- A sound that you got and give on keeps what its maker wrote about it. Its example stays too, as long as your track has no notes. A single drum says which key it is made for.

The Master and a track without a sound or effects have nothing to give.

## Edit

Undo and Redo say what they take back or bring again. The window goes to the place and lights it up for a moment. What came back is picked. Straight after you switched Solo, the loop or the metronome, or pulled the loop, Undo takes back that and nothing else, though the song file keeps none of it. A step from before you opened the song says "from last time". Select All, Delete Notes, Quantize and **Snap** work when the notes are open. With a block of the song picked, Delete Notes is Delete Bars; with a take picked it is Delete Take, and after a click on the name of a track it is Delete Track.

What Studio says goes away by itself after a few seconds. When something cannot be done, the reason also stands beside your hand, or under the picked track if you used a key. What you must not miss, such as a song that could not be saved, stays until something else is said.

Delete is always about what you picked last, one thing at a time. If it has taken away notes, bars, a take or an effect, pressing it again never takes the track. To delete a track, click its name first, or go to it with Up or Down while the notes are closed.

While you type a name or the tempo, Undo, Redo, Cut, Copy, Paste and Select All are for what you type, and the clipboard is that of the Mac.

Cut, Copy and Paste are in the Edit menu, with Cmd X, C and V. They take what is outlined, as Delete does, and say what it is: the notes, the bars of a block, a take, or, after a click on its name, the whole track. A group cannot be cut or copied, only the tracks in it. When you stop recording, the new take is the picked one. A track is pasted as a new track, with its sound, its notes and its lines, under the picked one. A locked track can be copied, but nothing is cut from it or pasted into it. After you copied a track the item is called **Paste Track**. What you copied stays until you copy something else or open another song; a Copy that cannot be done says so and leaves nothing to paste; other programs do not see it. In a text field the three keys belong to the text.

**Split at Playhead** (Cmd T) cuts the take of the picked track that lies under the red line, whichever take is picked; the piece behind the line is picked then. See [recording](recording.md). On a track with notes it cuts the block, once you have clicked the track or its notes; see [bars in the song](blocks.md).

**Keep Change** (K) and **Reject Change** (R) answer the question that comes when another program, for example your agent, has changed the song. If another program left a broken file or a song from an early PHYZOME, the second is **Restore Song**: it writes your song again.

## Track

- **New MIDI Track** (Option Cmd S): a track for notes, at the end of the list. It has no notes yet and sounds like keys. In an empty song it is the first one.
- **New Track with Sound**: the same with a sound you choose at once.
- **New Audio Track** (Option Cmd A): a track for your takes, at the end of the list. It can be chosen only where recording is; see [recording](recording.md). The button **New Track** over the tracks offers all three.
- **Sound**: another sound for the picked track. Bass, Keys, Pad, Lead, Kick, Snare and Hat are plain ones to begin with. Below the line stand the ready ones: Evening keys, Round bass, Silver voice, Sunrise pad, Paper harp, Small choir, Swarm, Wooden kick, Wooden snare, Thin hat, Blushing Bells, Thaw Box, Soaked Reel, Last Row, Warm Lap and Outer Hatch, and the drum kits Deep Kit, Punch Kit and Dusty Kit. The notes, the volume and the effects you put on the track stay. The knobs of the old sound go with it, and Cmd Z brings all of it back. A track that is called as its sound is called as the new one; a name of your own stays.
- **Repeat Take**, **Repeat Notes**, **Repeat Bars** (Edit, and under the right click): once more right behind, and again behind that each time you choose it. Pasting a second time goes behind the first in the same way.
- **Duplicate Track** (Cmd D): the same sound with the same notes, under the picked track. A copy of "Sub B2" is called "Sub B2 2". The sound is its own from then on: an effect you put on one is not on the other.
- **Rename Track**: type the name and press Return. Esc leaves it as it was. It stays as you typed it, up to 60 letters, also with signs, and two tracks may have the same. In the file of the song each track has a short name beside it, for "Sub B2" it is sub_b2: by that an agent and the command line find it.
- **Delete Track** (Cmd Backspace): Undo brings it back. The last track can go too; what is left is an empty song. If you delete a group, its tracks stay, without its volume and effects.
- **Show Sound**, **Show Notes**, **Mute**, **Solo**: for the picked track.
- **Lock**: protects the picked track from changes, and has a tick while it is on. Choose it again to unlock. It is also in the menu at the name in the sound's window.
- **Go to Track** has all tracks, with a tick at the picked one.
- **Add Effect**: a menu with all effects. What you choose there goes behind the others; at a plus in the row the same menu puts it in there. A right click on an effect shows it, turns it off or takes it away.

A locked track cannot be renamed or deleted. A song has room for 32 tracks.

## Song

- **Tempo…**: type the tempo; see [the tempo](tempo.md).
- **Make Song Longer** and **Make Song Shorter**: four bars more or fewer at the end. The item says how many bars the song has then.
- **End Song at Playhead**: the song ends with the bar in which the red line stands.
- **Fade Out**: the whole song gets softer over its last eight bars (half of a short song), down to nothing. It has a tick while it is on; choose it again to take it away. It goes along when the song gets longer or shorter.

Nothing is cut off. If a note, a take or a section lies behind the new end, the song stays as it is, and the line at the top left says what is there. A note that only sounds on over the new end stops there; it stays whole in the song, and the line says it. Each of these is one Undo.

- **Master Song** makes the song as loud as a finished one, as Finish It of the Master does. While it listens the item is **Stop Mastering**. **Loudness** then has Calm, Normal and Loud, and **Hear It Before Mastering** plays it as it was.

## Play

**Play** and **Stop**; when nothing plays, Stop is **Go to Start**. **Back 1 Bar** and **Forward 1 Bar**, **Loop** and **Metronome**. With a track for recordings picked: **Record**, **Record Again** from the same place, **Input…** for the small window of the input, **Microphone** and **Headphones** to choose them straight away, and **Monitor** for how you hear yourself: Off, Direct or With effects. If a list has nothing in it, it says **No Input** or **None**. When the disk was full at the end of a take, Record is **Try Again**. While the bar offers a take that did not come into the song, **Don't Ask Again** leaves it in its folder for good; see [recording](recording.md).

## View and Help

View has Zoom In, Zoom Out, Zoom to Song, Follow Playhead, Track Panel (I) and full screen. **Appearance** has As the Mac, Light and Dark: with the first one Studio is light or dark as the Mac is, and changes with it. What you choose is kept for the next start. **PHYZOME Help** in Help opens this manual. **Keyboard Shortcuts** shows the keys.

**Report a Problem…** in Help opens a small window with a text: which PHYZOME and which Mac this is, how large the window and the song are, and what kind of lines stood at the top last. No name of a song, a track or a file is in it. Read it, write above it what happened, press **Copy** and paste it into a message of your own. PHYZOME sends nothing itself.
