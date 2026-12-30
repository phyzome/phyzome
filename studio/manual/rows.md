# The rows

Every track of the song has a row. At its left you say how the track is heard. At its right you see where it plays. The track panel at the far left shows more about the track you picked; the key I closes and opens it.

- **Name.** Click it to pick the track. Double-click it to open [its sound](sound-window.md).
- **M** is mute: the track is silent. Press it again, and it is back. Mute is saved with the song.
- **S** is solo: you hear only this track. Press S on a second track, and you hear both. Solo is only for listening. It is not saved.
- **Volume** is the slider: how loud the track is. Pull its handle to the right for louder. A click on it changes nothing, and a press beside it only picks the track. The number beside it is the loudness, in decibels. 0.0 is not silence: it is where a new track begins. With a minus it is softer.
- **Pan** stands in the track panel, under Level: left or right. A double click, or Option and a click, puts it in the middle. The volume stands there once more.

For small steps, hold Shift first, then pull. A double click on the handle, or Option and a click, puts it to 0.0, as loud as the sound itself is.

A track you do not hear is pale. The picked track has a bar at its left, and the keys M and S are for that one. Up and Down pick the track above or below, as long as no note is picked.

The right click on the slider offers **Volume to 0 dB**, on the pan **Pan to Middle**. On the name it opens a menu with all you can do with the track.

What you did with pan, volume and mute is saved when you let go, and Undo takes it back: what was picked before is picked again. A pull shows the track, but the key Delete does not take that track then. Press Esc while you hold one, and it is as it was before.

A locked track keeps its pan and its volume until you unlock it. Lock is in the Track menu.

## The Master

The row at the bottom is the whole song. It stays in view however far you scroll; only in a low window it gives its place to the tracks while a sound is open. It has no M, S and pan, because everything goes through it.

- **The two long bars** show how loud the song is now, left and right. The 0 below them is full level.
- **LUFS**, at the right, is how loud the whole song is, in the unit streaming services use. Studio works it out by itself, silently, a few seconds after you open or change the song. A higher number is louder: -8 is louder than -14.
- **The number** beside the name is the highest point since you pressed it last. With a minus, what you have played since then was not too loud. With S on it counts only what you hear, but a sound file has all tracks. It turns red with a plus when the song goes over full level: there a saved sound file is cut off and may sound rough. A red mark in the strip over the song shows the first such place.
- **Press the number,** and the playhead goes to that place. The number begins again from there.
- **The slider** is the volume of the whole song. Pull its handle, with Shift for small steps. A double click on it puts it to 0.0, also when the song was opened with another volume. It is saved with the song, a sound file has it too, and Undo takes it back.

If the number is red, pull the slider down by a little more than it says. In Studio you do not hear that anything is cut off, because Studio plays softer than the file.

**Click the name Master** to pick it. The track panel, or with the panel closed the row at the foot, then says in words how loud the song is, and has Finish It and Export Song.

**Finish It** makes the whole song as loud as a finished one. It listens to the song, then puts a low cut, a compressor, a gain and a limiter on the Master. Press it once more while it listens, and nothing has changed. Afterwards you see:

- **Calm, Normal, Loud.** Finish It begins with Loud. Another word starts again from the song as it was. If you change the song so that it is no longer as loud as one of them, none is marked.
- **Undo** right after Finish It takes all of it back in one step. After a second word it goes back to the first one.
- A limiter that is on the Master already stays, and is used.
- **Before and After.** Before plays the song without what Finish It put in. It only changes what you hear, never the song. When the song changes, or you record, you hear After again.
- **Equally loud.** With it on, Before is played louder, so that both are equally loud and you hear only the difference in sound. Switch it off to hear how much louder the song has become.

Spotify plays loud songs softer, so there Normal and Loud end up about as loud as Calm. In a file or a video they stay louder.

The four on the Master cannot be opened and turned yet. While the Master is picked, keys such as M or Delete do nothing to a track. Click a track to go back to it.

If one of your tracks is called "master", the row has no slider: give that track another name.
