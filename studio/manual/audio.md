# Export Song

![A song while it is being saved](audio.png)

To send a song to somebody, choose **Export Song…** in the File menu, give it a name and a place, and press Export. You get one WAV file that every music program and every phone can play: 48,000 samples a second, 24 bit, stereo. The panel says how long the file will be. Under **As** you can choose a small M4A file instead, to send in a message.

The line at the top left says how far it is: "Saving My Song.wav, 40 %". You can go on playing and changing the song, and also open another one. The file holds the song as it was when you pressed Export; what you change meanwhile is not in it. **Cancel** stops it. One file is made at a time.

When it is done the line says "Saved: My Song.wav", and **Show in Finder** shows you the file. The little cross closes the line.

## What is in the file

The whole song, from the first beat to the last, with all tracks, lines and effects. What still sounds after the last beat, a room, an echo or a held note, rings out to its end, for at most 12 seconds. If it still sounds then, its last second fades out, and Studio tells you. A song that ends in silence ends with its last beat.

If the last sound has died away more than four seconds before the end of a song that you made with New, the file does not go on through the empty bars: it ends one second after that sound. An end that you set yourself, with **End Song at Playhead**, by making the song longer or shorter, or with **Fade Out**, is kept as you set it. So is the end of a copy, and of a song that came from elsewhere, as Studio cannot know whether somebody meant it. Then the panel has the box **Leave Out the Silence at the End**. An empty song makes no file: there is nothing to save yet.

- **M** is part of the song: a muted track is not in the file, and the panel names it.
- **S** is for listening. If a track is on Solo, the panel asks which you want: **All Tracks**, or **Only What Is Heard Now**. All Tracks is what you get if you choose nothing.
- **The loop** does not change the file, but you can have it alone, if the song has one switched on: **Only the Loop, Exactly** is one time round as you hear it while the loop goes on: what still rings at its end lies over its beginning. It is as long as the loop to the sample, so you can put it behind itself in any program and nothing clicks. Take WAV for that: an M4A is not the same to the sample at its two ends, and some programs put a few milliseconds of silence before it; **Only the Loop, Ringing Out** is cut out of the song and goes on until its last sound is gone.
- The metronome is never in the file.

If something of the song cannot be played, the window that asks for the name says what will be missing. If something turns out to be wrong only while the file is made, no file is made, and the line says so; save once more to leave it out.

## Too loud

Studio does not turn your song down. If it goes over full level, it says so afterwards: "It is 2.1 dB too loud in places and may distort". Then pull the slider of [the Master](rows.md), at the bottom, down by a little more than that and save again.

The file is louder than the same song in Studio, by 12 dB: Studio always plays that much softer, so that a loud song is not cut off while you work on it. The file has the level the song really has.

## If something goes wrong

The file comes into its place only when it is whole. If you cancel, close Studio, or the disk is full, a file that was there before under this name is still as it was, and no half file is left. The line says "Not saved" and why. If the computer itself stops in the middle, a hidden file whose name begins with a point can stay in the folder; you may throw it away.
