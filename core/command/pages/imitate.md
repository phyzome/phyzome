# A sound like a recording

Somebody gives you a recording and wants an instrument that sounds like it. The instrument is calculated: the recording is only measured and does not go into it. Use only recordings one may use. And you measure, you do not hear: say what the numbers say, and let the person listen.

A tone to practise on; with a real recording, begin below:

```sh
phyzome new heard --tempo 60 --bars 1
phyzome change heard '{"set":"sounds.pipe","to":{"title":"Pipe","rules":2,"knobs":{},"voice":[{"as":"open","do":"gate","attack":40,"release":150},{"as":"vib","do":"swing","hz":5},{"as":"s1","do":"sine","pitch":"key + vib * 0.08"},{"as":"s2","do":"sine","pitch":"key + vib * 0.08","times":2},{"as":"s3","do":"sine","pitch":"key + vib * 0.08","times":3},{"as":"air","do":"noise"},{"as":"puff","do":"low","in":"air","cutoff":2000}],"out":"(s1 * 0.1 * (1 + vib * 0.05) + s2 * 0.03 * (1 + vib * 0.3) + s3 * 0.012 * (1 + vib * 0.6) + puff * 0.004) * open * vel","ends":"open"}}' '{"set":"lines.chord","to":[[0,3,60,100],[0,3,63.936,100]]}' '{"set":"parts.pipe","to":{"sound":"pipe","line":"chord"}}'
phyzome render heard heard.wav
```

## 1. Measure

`phyzome measure` says how loud and bright something is and when it starts. Of a recording or a chord it names no notes, and of nothing the overtones. For these, save this as `listen.py`; it needs nothing but Python, and a WAV of 16 or 24 bits:

```py
import cmath, math, sys, wave
w = wave.open(sys.argv[1])
rate, ch, by, n = w.getframerate(), w.getnchannels(), w.getsampwidth(), w.getnframes()
raw = w.readframes(n)
x = [int.from_bytes(raw[i:i + by], "little", signed=True) / 256 ** by * 2 for i in range(0, len(raw), ch * by)]
at = int(float(sys.argv[2]) * rate)
if rate < 32000 or n - at < 52800: sys.exit(f"listen.py needs a WAV of 32 kHz or more, and {52800 / rate:.1f} seconds of it from the start point on")
db = lambda a: round(20 * math.log10(a + 1e-9), 1)
def tone(hz, o, m):  # how much of this pitch is in m samples from o on
    return sum(x[o + i] * (1 - math.cos(math.tau * i / m)) * cmath.exp(-1j * math.tau * hz * i / rate) for i in range(m)) * 2 / m
def fft(a):
    if len(a) == 1: return a
    e, o = fft(a[::2]), fft(a[1::2])
    t = [cmath.exp(-1j * math.tau * k / len(a)) * o[k] for k in range(len(o))]
    return [p + q for p, q in zip(e, t)] + [p - q for p, q in zip(e, t)]
if len(sys.argv) == 3:  # the strongest tones, and the noise between them
    m = 32768
    s = [abs(v) * 2 / m for v in fft([x[at + i] * (1 - math.cos(math.tau * i / m)) for i in range(m)])[:m // 2]]
    tops = sorted((k for k in range(60, m // 4) if s[k] == max(s[k - 20:k + 21])), key=lambda k: -s[k])[:12]
    for k in sorted(tops):
        a, b, c = (math.log(s[k + d] + 1e-12) for d in (-1, 0, 1))
        hz = (k + (a - c) / (a - 2 * b + c) / 2) * rate / m
        print(f"{hz:.1f} Hz, key {69 + 12 * math.log2(hz / 440):.2f}, {db(s[k])} dB")
    for hz in (250, 500, 1000, 2000, 4000, 8000):
        print(f"noise {hz} to {hz * 2} Hz: {db(sorted(s[hz * m // rate:hz * 2 * m // rate])[hz * m // rate // 2])} dB")
else:  # one key: its overtones, how far the loudness of each sways, and the vibrato
    f = 440 * 2 ** ((float(sys.argv[3]) - 69) / 12)
    for h in range(8, 0, -1):
        t = [tone(f * h, at + i * 1200, 4800) for i in range(41)]
        a = [abs(v) for v in t]
        print(f"overtone {h}: {db(sum(a) / 41)} dB, sways {(max(a) - min(a)) / (max(a) + min(a)):.0%}")
    turn = cmath.exp(-1j * math.tau * f * 1200 / rate)
    p = [1200 * math.log2(1 + cmath.phase(b / a * turn) / math.tau * rate / 1200 / f) for a, b in zip(t, t[1:])]
    mid = sum(p) / 40
    print(f"pitch: {mid:+.0f} cents from this key, sways {(max(p) - min(p)) / 2:.0f} cents, {sum((a > mid) != (b > mid) for a, b in zip(p, p[1:])) / 2:.0f} times a second")
```

```sh
python3 listen.py heard.wav 0.5
python3 listen.py heard.wav 0.5 60
python3 listen.py heard.wav 0.5 63.94
```

- **Find the notes first; it may be a chord.** The first command lists the strongest tones from second 0.5 on. A tone at 2, 3, 4 times the hertz of a lower one is most likely its overtone. What is left are the notes: here 60 and 63.94. Keys may lie between the notes; keep them so.
- **Then each note:** how loud its overtones are, how far each sways, and the vibrato. An overtone near one of another note is not to be trusted: measure it at another note. The recording has to go on for 1.2 seconds from there.
- **Start and end:** put the recording into a song, as below, and read `phyzome measure like heard --bars 1`: how fast it rises, and how it goes on.

## 2. Build

- One `sine` for each overtone, `times` 1, 2, 3 and so on, where the sound is nearly pure: flute, whistle, soft organ. -20 dB is 0.1, -40 dB is 0.01; only how they stand to each other matters now.
- `swing` for the vibrato, on the pitch and on the loudness. Let it move the upper overtones more than the first one, as measured.
- `noise` through `low` for breath.
- If the overtones differ from key to key, let the level follow: `0.02 + 0.04 * min(max((key - 60) / 4, 0), 1)` goes from 0.02 at key 60 to 0.06 at 64.

```sh
phyzome new like --tempo 60 --bars 1
phyzome add like heard.wav --track heard
phyzome change like '{"set":"sounds.flute","to":{"title":"Flute","rules":2,"knobs":{"breath":{"name":"Breath","low":0,"high":4,"start":1,"ends":["none","airy"]},"vibrato":{"name":"Vibrato","low":0,"high":2,"start":1,"ends":["still","deep"]}},"main":["breath","vibrato"],"voice":[{"as":"open","do":"gate","attack":40,"release":150},{"as":"vib","do":"swing","hz":5},{"as":"bend","do":"value","in":"vibrato * vib * 0.08"},{"as":"s1","do":"sine","pitch":"key + bend"},{"as":"s2","do":"sine","pitch":"key + bend","times":2},{"as":"s3","do":"sine","pitch":"key + bend","times":3},{"as":"air","do":"noise"},{"as":"puff","do":"low","in":"air","cutoff":2000}],"out":"(s1 * 0.079 * (1 + vibrato * vib * 0.04) + s2 * 0.023 * (1 + vibrato * vib * 0.27) + s3 * 0.009 * (1 + vibrato * vib * 0.5) + puff * breath * 0.003) * open * vel","ends":"open"}}' '{"set":"lines.flute_notes","to":[[0,3,60,100],[0,3,63.94,100]]}' '{"set":"parts.flute","to":{"sound":"flute","line":"flute_notes"}}'
```

## 3. Compare, equally loud

```sh
phyzome measure like heard
phyzome measure like flute
phyzome change like '{"set":"flute.mix.gain","to":1.27}'
phyzome render like mine.wav --tracks flute
python3 listen.py mine.wav 0.5
python3 listen.py mine.wav 0.5 63.94
```

Bring both to the same `loudness` with the gain: 2 dB are times 1.26. Only then compare the bands, the overtones and the noise, and mend what is furthest off. The script reads a vibrato a little too small, of both alike. Go on until nothing gets nearer.

**Then try other keys.** You have measured only the keys of the recording. Are lower and higher ones in tune, and about as loud?

```sh
phyzome change like '{"set":"flute.notes","to":[[0,1,48,100],[1,1,60,100],[2,1,72,100]]}'
phyzome measure like flute --over-time
phyzome change like '{"drop":"parts.heard"}'
phyzome save-sound like flute flute.json
```

## What it cannot do

A voice holds 24 blocks at most, so about eight overtones this way. Strings and choirs have many more; nobody has tried them like this, and a `saw` through a filter is the better beginning there. Near in numbers is not yet alike to the ear.
