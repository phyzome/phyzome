#!/usr/bin/env python3
"""Whether this phyzome makes the same files, to the byte, as phyzome 1.0.0 on a Mac, and what is newer as 1.2.0: the first song of README.md, every ready sound, every block
of a voice, every effect, recordings at two rates, a finished file, and whole songs whose parts stand between left and right.

  python3 -I command/test/same_sound.py PHYZOME EMPTY_FOLDER            compares with same_sound.txt beside this file
  python3 -I command/test/same_sound.py PHYZOME EMPTY_FOLDER --write    writes that list anew: only when a sound was changed on purpose
  THEIRS=FOLDER   the files of another system, made by the same command: then it also says by how much a file differs

The list was written with the released program. Nothing is played.
"""
import hashlib, json, os, re, shlex, struct, subprocess, sys, wave

program, room = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
here = os.path.dirname(os.path.abspath(__file__))
table = os.path.join(here, "same_sound.txt")
os.makedirs(room, exist_ok=True)
if os.listdir(room): sys.exit(f"{room} is not empty")
bad = []


def run(*words):
    p = subprocess.run([program, *words, "--json"], cwd=room, capture_output=True, text=True)
    try: said = json.loads(p.stdout)
    except ValueError: said = {"ok": False, "why": p.stdout[:200] + p.stderr[:200] + f" ended with {p.returncode}"}
    if not said["ok"]: bad.append(f"{' '.join(words)[:160]}: {said.get('at', '')} {said.get('why', '')} {said.get('limit', '')}")
    return said


def change(song, *changes): run("change", song, *map(json.dumps, changes))


def recording(name, rate, seconds):
    """A tone with a wavering pitch and gaps, made of whole numbers alone, so that every system writes the same file."""
    out, at = [], 0
    for i in range(int(rate * seconds)):
        slow = abs((i * 10 * 65536 // rate) % 131072 - 65536)
        at = (at + (196 * 65536 + 6 * slow) // rate) % 65536
        loud = 9000 if (i * 4 // rate) % 4 < 3 else 150
        out.append((abs(at - 32768) - 16384) * loud // 16384)
    with wave.open(os.path.join(room, name), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(rate)
        w.writeframes(struct.pack(f"<{len(out)}h", *out))


# The first song, by the page itself.
page = open(os.path.join(here, "../../README.md"), encoding="utf-8").read()
for line in re.search(r"## A first song\n\n```sh\n(.*?)```", page, re.S)[1].splitlines(): run(*shlex.split(line)[1:])

ready = run("sounds")["sounds"]
for s in ready:
    low = int(s["keys"].split(" ")[0])
    up = [low, low + 2, low + 3] if s.get("drums") else [low, low + 7, low + 12]
    run("new", "s_" + s["id"], "--bars", "2")
    run("add", "s_" + s["id"], s["id"], "--notes", json.dumps([[0, 1, up[0], 110], [1.5, 0.5, up[1], 60], [3, 2, up[2], 90], [5, 1, up[0], 127]]))
    run("render", "s_" + s["id"], f"sound_{s['id']}.wav")

NOTES = [[0, 1, 45, 110], [0, 1, 52, 70], [1.5, 0.5, 57, 40], [3, 2, 64, 100], [6, 1, 81, 127]]
OPEN = {"as": "open", "do": "gate", "attack": 5, "release": 90, "decay": 200, "sustain": 0.6}
WAVE = {"as": "wave", "do": "saw"}


def of_sound(name, voice, out, after=()):
    run("new", name, "--bars", "2")
    sound = {"title": "It", "rules": 2, "knobs": {}, "voice": voice, "out": out, "ends": "open"}
    if after: sound["after"] = list(after)
    change(name, {"set": "sounds.it", "to": sound}, {"set": "lines.it_notes", "to": NOTES}, {"set": "parts.it", "to": {"sound": "it", "line": "it_notes"}})


VOICE = {
    "gate": ({}, "wave * it"), "fall": ({"time": 240}, "wave * it"), "value": ({"in": "open * 0.5 + 0.1"}, "wave * it"),
    "sine": ({"shift": "wave * 2", "detune": 7}, "it"), "saw": ({"times": 2, "detune": -9, "start": 0.3}, "it"), "pulse": ({"width": "0.3 + open * 0.2", "second": 0.8}, "it"),
    "swing": ({"hz": 6.5}, "wave * (1 + it * 0.5)"), "noise": ({}, "it"),
    "low": ({"in": "wave", "cutoff": "300 + open * 4000", "resonance": 0.7}, "it"), "band": ({"in": "wave", "cutoff": 900, "resonance": 0.5}, "it"), "high": ({"in": "wave", "cutoff": 1500, "resonance": 0.3}, "it"),
    "drum": ({"drum": "snare", "size": 1.1, "ring": 0.8, "stick": "vel - 0.5"}, "it * 8"),
    "pluck": ({"string": "nylon", "place": 0.3, "palm": 0.4, "tone": 2, "snap": 0.5}, "it * 8"),
    "mild": ({"in": "wave", "cutoff": 700}, "it"), "drive": ({"in": "wave", "amount": 0.7}, "it"), "warm": ({"in": "wave", "amount": 0.7}, "it"),
}
for block, (inputs, out) in VOICE.items():
    of_sound("v_" + block, [OPEN, WAVE, {"as": "it", "do": block, **inputs}], f"({out}) * open * 0.15")
    run("render", "v_" + block, f"block_{block}.wav")

# A bow plays one joined line, so its sound has glide.
run("new", "v_bow", "--bars", "2")
change("v_bow", {"set": "sounds.it", "to": {"title": "It", "rules": 2, "knobs": {}, "glide": 12, "voice": [{"as": "it", "do": "bow", "string": "violin", "weight": 0.6, "hair": 2}], "out": "it", "ends": "it"}},
       {"set": "lines.it_notes", "to": [[0, 1.05, 62, 110], [1, 0.3, 64, 70], [1.25, 0.3, 69, 90], [1.5, 1.2, 81, 127], [3, 0.5, 57, 40]]}, {"set": "parts.it", "to": {"sound": "it", "line": "it_notes"}})
run("render", "v_bow", "block_bow.wav")

EFFECTS = {
    "worn_tape": {}, "echo": {"add": 0.6, "cross": 1}, "space": {"add": 0.5}, "chorus": {"add": 0.6}, "cut": {"from": 200, "to": 3000}, "center": {"below": 300},
    "bell_eq": {"hz": 900, "db": 9, "q": 2}, "press": {"over": -30, "up": 6}, "color": {"amount": 0.7}, "crush": {"amount": 0.6}, "fold": {"amount": 0.6}, "clip": {"amount": 0.5},
    "tamer": {"over": -50}, "push": {"amount": 0.7, "give": 0.4}, "opening": {"usual": -24}, "doubles": {"add": 0.7}, "retune": {"to": 55}, "tone": {"low": 6, "middle": -4, "high": 5},
    "highs": {"hz": 400}, "lows": {"hz": 300, "add": 1.5}, "squeeze": {"over": -35, "up": 5}, "lift": {"db": -7}, "touch": {}, "tremble": {"hz": "tempo / 0.5", "depth": 0.8, "square": 0.4},
    "hush": {"below": -30, "by": 40}, "worn_echo": {"add": 0.6}, "speaker": {}, "room": {"add": 0.6, "time": 2.5},
    "microphone": {"kind": "ribbon", "distance": 8}, "place": {"across": -0.6, "away": 0.4, "up": 1}, "strike": {"hit": 6, "tail": -12}, "blend": {"db": -6},
    "open_strings": {"add": 2},
}
recording("tone48.wav", 48000, 3)
recording("tone44.wav", 44100, 3)
for effect, inputs in EFFECTS.items():
    it = {"as": "it", "do": effect, **inputs}
    # What only moves the sides needs some.
    of_sound("e_" + effect, [OPEN, WAVE], "wave * open * 0.2", [{"as": "wide", "do": "chorus"}, it] if effect == "center" else [it])
    run("render", "e_" + effect, f"effect_{effect}.wav")
    run("new", "r_" + effect, "--bars", "2")
    run("add", "r_" + effect, "tone48.wav", "--track", "voice")
    change("r_" + effect, {"add": "voice.after", "item": it})
    run("render", "r_" + effect, f"voice_{effect}.wav")
of_sound("e_ceiling", [OPEN, WAVE], "wave * open * 0.9")
change("e_ceiling", {"add": "master.after", "item": {"as": "top", "do": "ceiling", "top": -6}})
run("render", "e_ceiling", "effect_ceiling.wav")
run("new", "rate", "--bars", "2")
run("add", "rate", "tone44.wav", "--track", "voice")
run("render", "rate", "voice_at_44100.wav")

# Whole songs. Where a part stands between left and right is a sine and a cosine of its own, so there are many places; other tempos, levels, ducking and
# recordings at other rates come along. WHERE: (tempo, rate of a recording or 0, finished too, the parts: (sound, place, level, effect or "")).
WHERE = [
    (61, 0, True, [("wood_kick", -0.037, 0.9, ""), ("silver_voice", 0.731, 0.62, "echo"), ("glass_steps", -0.618, 0.8, ""), ("round_bass", 0.113, 1.1, "color")]),
    (83.5, 44100, False, [("dusty_clap", 0.271, 0.7, "room"), ("bronze_bell", -0.909, 0.55, "")]),
    (97, 0, False, [("thin_hat", 0.5, 0.45, ""), ("wood_snare", -0.25, 1, "push"), ("round_bass", 0.049, 1.3, ""), ("glass_steps", 0.857, 0.5, "chorus")]),
    (120, 22050, True, [("deep_kit", -0.333, 1, ""), ("silver_voice", 0.997, 0.4, "tamer")]),
    (133.7, 96000, False, [("dusty_kit", 0.193, 0.8, "worn_tape"), ("bronze_bell", -0.481, 0.75, "opening")]),
    (148, 0, False, [("wood_kick", 0.007, 1.2, ""), ("thin_hat", -0.763, 0.6, "tremble"), ("glass_steps", 0.377, 0.9, "doubles"), ("silver_voice", -0.149, 0.66, "")]),
    (166, 48000, False, [("wood_snare", 0.611, 0.85, "worn_echo"), ("round_bass", -0.087, 1, "squeeze")]),
    (172.25, 0, True, [("deep_kit", 0.021, 1.05, ""), ("bronze_bell", 0.689, 0.5, "space"), ("round_bass", -1, 0.7, ""), ("dusty_clap", 1, 0.6, "")]),
]
for rate in (22050, 96000): recording(f"tone{rate // 1000}.wav", rate, 3)
for i, (tempo, rate, finished, parts) in enumerate(WHERE, 1):
    song = f"where_{i}"
    run("new", song, "--bars", "2", "--tempo", str(tempo))
    if rate: parts = parts + [("", (-1) ** i * (0.153 + 0.071 * i), 0.8, "")]
    for k, (sound, place, level, effect) in enumerate(parts):
        track = f"t{k}"
        if sound:
            s = next(x for x in ready if x["id"] == sound)
            low = int(s["keys"].split(" ")[0])
            up = [low, low + 2, low + 3] if s.get("drums") else [low, low + 5, low + 12]
            run("add", song, sound, "--track", track, "--notes", json.dumps([[0.25 * k, 1, up[0], 105], [1.37 + 0.5 * k, 0.6, up[1], 64], [3.5, 1.9, up[2], 88], [6.125, 1, up[0], 31 + 20 * k]]))
        else: run("add", song, f"tone{rate // 1000}.wav", "--track", track)
        change(song, {"set": f"{track}.mix.pan", "to": round(place, 3)}, {"set": f"{track}.mix.gain", "to": level})
        if effect: change(song, {"add": f"{track}.after", "item": {"as": "it", "do": effect, **EFFECTS[effect]}})
        if k == 1: change(song, {"set": f"{track}.duck", "to": {"by": "t0", "down": 6.5}})
    run("render", song, f"{song}.wav")
    if finished: run("finish", song, f"{song}_finished.wav", "--loudness", "normal")

# Every block the program has is among them.
blocks = open(os.path.join(here, "../../one/src/blocks.blood"), encoding="utf-8").read()
left = set(re.findall(r'^        block\("(\w+)"', blocks, re.M)) ^ {*VOICE, *EFFECTS, "bow", "ceiling"}
if left: bad.append(f"no song here, or no block there: {sorted(left)}")


def samples(path):
    """The samples of a WAV as numbers, 1 for full level."""
    b = open(path, "rb").read()
    at, form, data = 12, None, b""
    while at + 8 <= len(b):
        name, size = b[at:at + 4], struct.unpack_from("<I", b, at + 4)[0]
        if name == b"fmt ": form = struct.unpack_from("<HHIIHH", b, at + 8)
        if name == b"data": data = b[at + 8:at + 8 + size]
        at += 8 + size + (size & 1)
    bits = form[5]
    if bits == 32 and form[0] != 1: return struct.unpack(f"<{len(data) // 4}f", data)
    n = bits // 8
    return [int.from_bytes(data[i:i + n], "little", signed=True) / (1 << (bits - 1)) for i in range(0, len(data) - n + 1, n)]


def apart(mine, other):
    a, b = samples(mine), samples(other)
    if len(a) != len(b): return f"{len(a)} samples and {len(b)}"
    off = [abs(x - y) for x, y in zip(a, b)]
    first = next((i for i, x in enumerate(off) if x), None)
    return "only the head differs" if first is None else f"{sum(1 for x in off if x)} of {len(off)} samples differ, the first is {first}, the most is {max(off):.3g} of full level"


made = {f: hashlib.sha256(open(os.path.join(room, f), "rb").read()).hexdigest() for f in sorted(os.listdir(room)) if f.endswith(".wav") and not f.startswith((".", "tone"))}
if "--write" in sys.argv[3:]:
    if not bad: open(table, "w").write("".join(f"{v}  {k}\n" for k, v in made.items()))
else:
    want = {k: v for v, k in (line.split() for line in open(table))}
    for f in sorted(want.keys() | made.keys()):
        if want.get(f) != made.get(f):
            other = os.path.join(os.environ.get("THEIRS", ""), f)
            bad.append(f"{f}: " + ("not made" if f not in made else "not in the list" if f not in want else "another file than on the Mac" + (": " + apart(os.path.join(room, f), other) if "THEIRS" in os.environ and os.path.exists(other) else "")))
print(f"{len(made)} files, {len(bad)} wrong")
for x in bad: print("- " + x)
sys.exit(bool(bad) or len(made) < 110)
