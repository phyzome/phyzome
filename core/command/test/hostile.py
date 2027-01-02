#!/usr/bin/env python3
"""What a mistyped path, and a song's folder that came from a stranger, can do: nothing that takes long, and nothing that takes the memory.

  python3 -I core/command/test/hostile.py PHYZOME EMPTY_FOLDER

The large files hold nothing: they have a length and take no room, where the disk can do that.
"""
import hashlib, json, math, os, random, shutil, struct, subprocess, sys, time

program, room = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
os.makedirs(room, exist_ok=True)
if os.listdir(room):
    sys.exit(f"{room} is not empty")
os.chdir(room)
wrong = []
if os.geteuid() == 0: sys.exit("not as root: for root no folder is shut")


def judge(what, good, more=""):
    print(f"{'good ' if good else 'WRONG'} {what}" + ("" if good else f": {str(more)[:400]}"), flush=True)
    if not good:
        wrong.append(what)


def run(*words, seconds=20, most=1500):
    """The answer, with how long it took and the most memory in MB. Whoever takes longer or more is stopped."""
    with open("said", "w+b") as said:
        began = time.monotonic()
        p = subprocess.Popen([program, *words, "--json"], stdout=said, stderr=subprocess.DEVNULL)
        why = ""
        while p.poll() is None:
            if time.monotonic() - began > seconds: why = f"stopped after {seconds} seconds"
            else:
                now = subprocess.run(["ps", "-o", "rss=", "-p", str(p.pid)], capture_output=True, text=True).stdout.strip()
                if now and int(now) > most * 1024: why = f"stopped at {int(now) // 1024} MB"
            if why: p.kill(); p.wait(); break
            time.sleep(0.02)
        took = time.monotonic() - began
        said.seek(0)
        text = said.read().decode()
    try: a = json.loads(text)
    except ValueError: a = {"ok": False, "why": why or "no answer: " + text[:200], "do": ""}
    a["took"] = took
    return a


def wav(path, frames, channels=1, rate=48000, value=9000):
    n = frames * channels * 2
    with open(path, "wb") as f:
        f.write(struct.pack("<4sI4s4sIHHIIHH4sI", b"RIFF", 36 + n, b"WAVE", b"fmt ", 16, 1, channels, rate, rate * channels * 2, channels * 2, 16, b"data", n))
        f.write(struct.pack("<h", value) * min(2400, frames * channels))
        f.truncate(44 + n)


def song(name):
    with open(name + "/song.json") as f: return json.load(f)


# ---- a path that leads nowhere

open("r.wav", "w").close()
run("new", "night", "--bars", "4")
run("add", "night", "round_bass", "--track", "bass", "--notes", "[[0,1,40,100]]")
os.makedirs("shut")
os.chmod("shut", 0)
most = os.pathconf(".", "PC_NAME_MAX")
for what, path, why in (("a file in the place of a folder", "r.wav/x", "no folder"), ("a name that is too long", "a" * 300, "too long"), ("a folder that may not be looked into", "shut/x", "may not be")):
    for words in (["new", path], ["save-sound", "night", "bass", path + ".json"]):
        a = run(*words)
        judge(f"{words[0]}: {what}", not a["ok"] and why in a["why"] and a["do"], a)
a = run("render", "night", "shut/x.wav")
judge("render into a folder that may not be looked into", not a["ok"] and "may not be" in a["why"], a)
os.chmod("shut", 0o755)
for end, words in (("", ["new"]), (".json", ["save-sound", "night", "bass"])):
    name = "b" * (most - len(end)) + end
    run(*words, name)
    a = run(*words, name)
    judge(f"{words[0]}: the longest name there can be, twice", not a["ok"] and "is there already" in a["why"] and a["do"].endswith("take another name"), a)
    name = ("c" if end else "d") + end
    run(*words, name)
    a = run(*words, name)
    judge(f"{words[0]}: a name that is taken, and the next one is offered", not a["ok"] and a["do"].endswith(name.replace(end, "") + "-2" + end), a)
for n in range(1, 1100): os.makedirs("many" if n == 1 else f"many-{n}")
a = run("new", "many")
judge("new: a thousand names are taken", not a["ok"] and "is there already" in a["why"] and a["do"] == "take another name", a)

# ---- recordings

wav("voice.wav", 24000)
run("new", "mine", "--bars", "4")
a = run("add", "mine", "voice.wav", "--track", "voice")
judge("a recording", a["ok"], a)
audio = "mine/song audio"
os.chmod(audio, 0o600)
a = run("add", "mine", "voice.wav", "--track", "more")
os.chmod(audio, 0o755)
judge("a folder of recordings that cannot be looked into", not a["ok"] and sorted(os.listdir(audio)) == ["voice.wav"], [a, os.listdir(audio)])

# Left by a program that was killed while it copied: what is old enough goes with the next recording, and only what is surely ours.
old, now = time.time() - 7200, time.time()
left = {".11-22.part": (b"RIFF1234WAVE", old), ".11-22-3.part": (b"", old), ".12-22.part": (b"RIFF1234WAVE", now), ".11-23.part": (b"something else", old), ".mine-1.part": (b"RIFF", old), ".11-24-a.part": (b"RIFF", old), "11-25.part": (b"RIFF", old)}
for name, (b, when) in left.items():
    with open(f"{audio}/{name}", "wb") as f: f.write(b)
    os.utime(f"{audio}/{name}", (when, when))
os.symlink("../../voice.wav", f"{audio}/.11-26.part")
a = run("add", "mine", "voice.wav", "--track", "more")
judge("a copy that was left behind goes, and nothing else", a["ok"] and sorted(os.listdir(audio)) == sorted([x for x in left if not x.startswith(".11-22")] + [".11-26.part", "voice.wav", "voice_2.wav"]), [a, sorted(os.listdir(audio))])

# Forty recordings that are missing, beside files of a gigabyte: empty ones, WAVs of another length, and one that says what the song says and has a long tail.
def missing(name, count, like="voice"):
    shutil.copytree("mine", name)
    v = song(name)
    line, base = v["lines"][v["parts"]["voice"]["line"]], v["recordings"][like]
    for i in range(count):
        v["recordings"][f"m{i}"] = dict(base, file=f"m{i}.wav", sha256="%064x" % (i + 1))
        line.append({"as": f"at_m{i}", "at": 1 + i / 10, "of": f"m{i}", "from": 0, "to": 0.4, "fades": [3, 3]})
    with open(name + "/song.json", "w") as f: json.dump(v, f)
    return v


v = missing("far", 40)
at = "far/song audio/"
for i in range(4):
    with open(f"{at}z{i}.wav", "wb") as f: f.truncate(1 << 30)
    wav(f"{at}y{i}.wav", (1 << 29) - 100)
    with open(f"{at}x{i}.wav", "wb") as f: f.write(b"RIFF\0\0\0\0WAVE"); f.truncate(1 << 30)
a = run("check", "far", most=400)
judge(f"forty that are missing beside twelve large files ({a['took']:.1f} s)", a["took"] < 5 and "m0.wav is missing" in json.dumps(a), a)
shutil.copy("voice.wav", at + "zz.wav")
wav(at + "aa.wav", 24000, value=9001)
os.remove(at + "voice.wav")
a = run("render", "far", "far.wav", "--without-missing", most=400)
judge("the same recording under another name is found among them", a["ok"] and "voice.wav is not there, but voice_2.wav is the same file" in json.dumps(a), a)
os.remove(at + "voice_2.wav")
a = run("render", "far", "far.wav", "--without-missing", most=400)
judge("and under a name that comes last", a["ok"] and "voice.wav is not there, but zz.wav is the same file" in json.dumps(a), a)
os.remove(at + "zz.wav")
with open(at + "aa.wav", "r+b") as f: f.truncate(1 << 30)
a = run("check", "far", seconds=40, most=400)
judge(f"one that says what the song says, with a long tail, is read once ({a['took']:.1f} s)", a["took"] < 10 and "voice.wav is missing" in json.dumps(a), a)
# Under its own name, and not the one the song means.
wav(at + "voice.wav", (1 << 29) - 100)
for i in range(20): os.symlink("voice.wav", f"{at}l{i}.wav")
a = run("check", "far", seconds=40, most=400)
judge(f"a file that became a gigabyte ({a['took']:.1f} s)", a["took"] < 10 and "the song says" in json.dumps(a), a)
shutil.rmtree("far")
# Beside a WAV stands more than sound, and it is found all the same.
v = missing("rich", 0)
with open("voice.wav", "rb") as f: b = f.read()
b = b[:12] + b"LIST" + struct.pack("<I", 300001) + bytes(300002) + b[12:] + b"note" + struct.pack("<I", 90000) + bytes(90000)
for name in v["recordings"]: v["recordings"][name]["sha256"] = hashlib.sha256(b).hexdigest()
with open("rich/song.json", "w") as f: json.dump(v, f)
for name in ("voice.wav", "voice_2.wav"): os.remove("rich/song audio/" + name)
with open("rich/song audio/other.wav", "wb") as f: f.write(b)
a = run("check", "rich")
judge("one with a picture in front and notes behind is found", a["ok"] and "other.wav is the same file" in json.dumps(a), a)

# ---- what is said

os.makedirs("else")
os.rename("night/song versions", "else/song versions")
os.symlink("../else/song versions", "night/song versions")
a = run("change", "night", '{"set":"bpm","to":90}')
judge("the folder of the versions is a link, and that is said", not a["ok"] and "link" in a["do"] + a["why"] and "make room" not in a["do"], a)
a = run("versions", "night")
judge("and so for the list of the versions", not a["ok"] and "link" in a["do"] + a["why"], a)
os.remove("night/song versions")
os.rename("else/song versions", "night/song versions")
os.rename("night/song versions/versions.jsonl", "else/v.jsonl")
os.symlink("../../else/v.jsonl", "night/song versions/versions.jsonl")
a = run("change", "night", '{"set":"bpm","to":90}')
judge("versions.jsonl is a link, and that is said", not a["ok"] and "link" in a["do"] + a["why"], a)
with open("loud.wav", "wb") as f:
    f.write(struct.pack("<4sI4s4sIHHIIHH4sI", b"RIFF", 36 + 40, b"WAVE", b"fmt ", 16, 3, 1, 48000, 192000, 4, 32, b"data", 40) + struct.pack("<10f", *[3e38] * 10))
a = run("add", "mine", "loud.wav", "--track", "loud")
judge("a WAV with numbers beyond any sound", not a["ok"] and a["at"] == "loud.wav" and "dB" in a["why"], a)

# ---- a log in which many lines name one copy

def crc32c(b):
    c = 0xFFFFFFFF
    for x in b: c = table[(c ^ x) & 255] ^ (c >> 8)
    return c ^ 0xFFFFFFFF


table = []
for i in range(256):
    for _ in range(8): i = (i >> 1) ^ (0x82F63B78 if i & 1 else 0)
    table.append(i)
log = "mine/song versions/versions.jsonl"
big = open("mine/song.json").read() + " " * 4000000
with open("mine/song versions/whole big.json", "w") as f: f.write(big)
kept, total = os.path.getsize(log), crc32c(big.encode())
with open(log, "a") as f:
    for n in range(10, 3010):
        body = json.dumps({"n": n, "time": "2026-12-31T00:00:00Z", "who": "x", "made": "edit", "hand": 0, "to": 0, "join": False, "never": [], "what": "w", "changes": [], "size": len(big), "sum": total, "whole": "whole big.json", "cuts": []}, separators=(",", ":"))[:-1]
        f.write(f'{body},"check":"{len(body)} {crc32c(body.encode())}"}}\n')
a = run("versions", "mine", "--last", "3000")
judge(f"three thousand versions that name one copy ({a['took']:.1f} s)", a["ok"] and a["took"] < 2 and "readable" not in json.dumps(a["versions"]), str(a)[:300])

# ---- real drums: as many as a song may hold, struck all the time and turned up as far as it goes; and more than that

NAMES = "kick snare high_tom mid_tom low_tom shut_hat half_hat open_hat foot_hat ride crash bell".split()


def drums(name, after, tracks, steps, kit=21):
    run("new", name, "--tempo", "120", "--bars", "4")
    s = song(name)
    one = lambda k: {"voice": [{"as": "hit", "do": "drum", "drum": NAMES[k % 12], "size": 2, "ring": 2, "stick": 1}], "out": "hit", "ends": "hit", "after": after}
    s["sounds"]["k"] = {"title": "K", "knobs": {}, "kit": {str(30 + k): one(k) for k in range(kit)}}
    s["lines"]["l"] = [[i * steps, 0.05, 30 + k, 127] for i in range(int(16 / steps)) for k in range(kit)]
    for n in range(tracks): s["parts"][f"t{n}"] = {"sound": "k", "line": "l"}
    with open(name + "/song.json", "w") as f: json.dump(s, f)
    # As much as a song may hold, far more than one would: a fast Mac needs 50 s for it, a rented machine with a slower chip 90 and more.
    return run("render", name, name + ".wav", seconds=300, most=400)


near = [{"as": "stands", "do": "place", "across": -2.5, "away": 3, "up": 2.5, "close": 6, "above": 6, "walls": 1}]
a = drums("many_drums", near, 3, 0.5)
judge(f"sixty-three real drums at once ({a['took']:.1f} s)", a["ok"] and a["peak_db"] < 30, a)
a = drums("too_many_drums", near, 4, 0.5)
judge("and one kit more is refused", not a["ok"] and "may have 64" in a["why"], a)
a = drums("loud_drums", [{"as": f"m{n}", "do": "microphone", "kind": "kick", "distance": 3, "pattern": "both"} for n in range(4)] + [{"as": f"s{n}", "do": "strike", "hit": 12, "tail": 12} for n in range(4)], 1, 0.5, 2)
judge("microphones and strikes turned up as far as they go stay within bounds", a["ok"] and a["peak_db"] < 24 and a["cut_off"] > 0 and "too loud" in json.dumps(a["warnings"]), a)
a = drums("a_roll", [], 1, 0.001, 1)
judge(f"two thousand strokes a second ({a['took']:.1f} s)", a["ok"] and a["took"] < 20, a)

def strings(name, voice, notes, tracks, glide=None, after=(), knob=None):
    run("new", name, "--tempo", "120", "--bars", "4")
    s = song(name)
    knobs = {"x": {"name": "X", "low": -1, "high": 1, "start": knob}} if knob is not None else {}
    s["sounds"]["k"] = {"title": "K", "rules": 2, "knobs": knobs, **({"glide": glide} if glide else {}), "voice": [{"as": "it", **voice}], "out": "it", "ends": "it", "after": list(after)}
    s["lines"]["l"] = notes
    for n in range(tracks): s["parts"][f"t{n}"] = {"sound": "k", "line": "l"}
    with open(name + "/song.json", "w") as f: json.dump(s, f)
    return run("render", name, name + ".wav", seconds=150, most=400)


def plucked_kits(name, kit, tracks):
    run("new", name, "--tempo", "120", "--bars", "1")
    s = song(name)
    s["sounds"]["k"] = {"title": "K", "rules": 2, "knobs": {}, "kit": kit}
    s["lines"]["l"] = [[0, 3, int(k), 100] for k in kit]
    for n in range(tracks): s["parts"][f"t{n}"] = {"sound": "k", "line": "l"}
    with open(name + "/song.json", "w") as f: json.dump(s, f)
    return run("render", name, name + ".wav", seconds=150, most=400)

HARD = {"do": "pluck", "string": "steel", "place": 0.04, "tone": 6, "ring": 2, "release": 5000, "reach": 0}
a = strings("a_grip_of_forty", HARD, [[i / 16, 4, 20 + (i * 7 + k * 5) % 90, 127] for i in range(256) for k in range(4)], 8, after=[{"as": "o", "do": "open_strings", "add": 4}])
judge(f"a guitar with a thousand notes on six strings, eight times ({a['took']:.1f} s)", a["ok"] and a["took"] < 60 and a["peak_db"] < 40, a)
BOW = {"do": "bow", "string": "violin", "loud": 0.6, "vibrato": 3, "pace": 1.6, "weight": 1, "place": 1, "hair": 3}
a = strings("a_bow_gone_mad", BOW, [[i / 64, 0.02, (i * 37) % 128, 127] for i in range(1024)], 8, glide=2000)
judge(f"a bow with a hundred and twenty-eight notes a second, eight times ({a['took']:.1f} s)", a["ok"] and a["took"] < 60 and a["peak_db"] < 40, a)
for low in (0, 1, 2, 3, 40, 127):
    for who in ("violin",):
        a = strings(f"at_the_bridge_{who}_{low}", {"do": "bow", "string": who, "loud": "x", "place": "x + 0.6", "weight": 0.15}, [[i, 0.9, low, 1 + 42 * i] for i in range(4)], 1, glide=12, knob=-0.6)
        judge(f"a {who} on key {low} at the end of its string", a["ok"] and a["peak_db"] < 24, a)
kit_of = lambda keys: {str(k): {"voice": [{"as": "it", "do": "pluck", "string": "steel"}], "out": "it", "ends": "it"} for k in range(40, 40 + keys)}
a = plucked_kits("sixty_four_guitars", kit_of(16), 4)
judge(f"sixty-four guitars ({a['took']:.1f} s)", a["ok"] and a["took"] < 60, a)
a = plucked_kits("too_many_guitars", kit_of(16), 5)
judge("and one kit of them more is refused", not a["ok"] and "may have 64" in a["why"], a)
a = strings("two_bows", BOW, [[0, 1, 69, 90]], 1)
judge("a bow without glide is refused", not a["ok"] and "glide" in a["limit"], a)

# Songs by lot, the same ones every time: each input at one of its ends or somewhere, divisions by nothing, keys and strengths of all kinds.
DRUMS = "kick snare high_tom mid_tom low_tom shut_hat half_hat open_hat foot_hat ride crash bell".split()
VOICES = {"drum": dict(size=(0.5, 2), ring=(0.25, 2), stick=(-1, 1), even=(0, 1), mute=(5, 5000)),
          "pluck": dict(place=(0.04, 0.5), tone=(-6, 6), palm=(0, 1), ring=(0.25, 2), snap=(0, 1), reach=(0, 36), release=(5, 5000)),
          "bow": dict(loud=(-0.6, 0.6), vibrato=(0, 3), pace=(0.5, 1.6), weight=(0, 1), place=(0, 1), dark=(-0.2, 0.5), hair=(0, 3))}
EFFECTS = {"microphone": dict(kind=(0, 3), distance=(3, 200), pattern=(0, 3), edge=(0, 1)), "place": dict(across=(-2.5, 2.5), away=(-1, 3), up=(0, 2.5), close=(-60, 6), above=(-60, 6), walls=(0, 1)),
           "strike": dict(hit=(-12, 12), tail=(-24, 12)), "blend": dict(db=(-60, 12)), "open_strings": dict(add=(0, 4))}


def by_lot(r, inputs, words):
    out = {}
    for name, (low, high) in inputs.items():
        if r.random() < 0.75: out[name] = r.choice([low, low, high, high, round(low + (high - low) * r.random(), 3), r.choice(words)])
    return out


def block_by_lot(r, kind):
    what = {"drum": {"drum": r.choice(DRUMS)}, "pluck": {"string": r.choice(["steel", "nylon"])}, "bow": {"string": "violin"}}[kind]
    return {"as": "it", "do": kind, **by_lot(r, VOICES[kind], ["(vel-vel)/(vel-vel)", "1/(vel-vel)", "x", "vel*1000-500", "0-x*9999"]), **what}


def effects_by_lot(r):
    kinds = [r.choice(list(EFFECTS)) for _ in range(r.randint(0, 3))]
    return [{"as": f"a{j}", "do": k, **by_lot(r, EFFECTS[k], ["1/(x-x)", "x", "0-x*9999"])} for j, k in enumerate(kinds)]


answers = {"ok": 0, "refused": 0}
for n in range(160):
    r = random.Random(n)
    name, kind, bare = f"lot{n}", r.choice(list(VOICES)), {"title": "K", "rules": 2, "knobs": {"x": {"name": "X", "low": -100, "high": 100, "start": r.choice([-100, 0, 100])}}}
    sound = {**bare, "voice": [block_by_lot(r, kind)], "out": "it", "ends": "it", "after": effects_by_lot(r), **({"glide": r.choice([0, 12, 2000])} if kind == "bow" else {})}
    if kind != "bow" and r.random() < 0.4:
        sound = {**bare, "hands": r.choice([0, 1]), "after": effects_by_lot(r), "kit": {str(k): {"voice": [block_by_lot(r, r.choice(["drum", "pluck"]))], "out": "it", "ends": "it", "after": effects_by_lot(r)} for k in (0, 36, 127)}}
    beats = sorted({round(7.9 * r.random(), 3) for _ in range(r.choice([1, 6, 40]))})
    notes = [[b, min(r.choice([0.001, 0.1, 1, 8]), 8 - b), r.choice([0, 1, 2, 3, 36, 127, r.randint(0, 127)]) if "kit" not in sound else r.choice([0, 36, 127]), r.choice([1, 127, r.randint(1, 127)])] for b in beats]
    run("new", name, "--tempo", str(r.choice([20, 60, 300])), "--bars", "2")
    s = song(name)
    s["sounds"]["k"], s["lines"]["l"] = sound, notes
    s["parts"]["t"] = {"sound": "k", "line": "l", **({"drawn": {"x": [[0, -100], [1, 100, "hold"], [2, -100, "smooth"], [7, 100]]}} if r.random() < 0.5 else {})}
    with open(name + "/song.json", "w") as f: json.dump(s, f)
    a = run("render", name, name + ".wav", seconds=60, most=400)
    # An answer of its own, and a sound: whatever else is a fault, and named.
    said = a["ok"] or "at" in a
    answers["ok" if a["ok"] else "refused"] += 1
    if not said or a["ok"] and not a["peak_db"] < 60: judge(f"song {n} by lot", False, a)
    for left in (name + ".wav",):
        if os.path.exists(left): os.remove(left)
judge(f"songs by lot: {answers['ok']} sound, {answers['refused']} are refused", answers["ok"] > 100, answers)

print(f"{len(wrong)} wrong")
sys.exit(1 if wrong else 0)
