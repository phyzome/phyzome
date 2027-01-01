#!/usr/bin/env python3
"""What a mistyped path, and a song's folder that came from a stranger, can do: nothing that takes long, and nothing that takes the memory.

  python3 -I core/command/test/hostile.py PHYZOME EMPTY_FOLDER

The large files hold nothing: they have a length and take no room, where the disk can do that.
"""
import hashlib, json, math, os, shutil, struct, subprocess, sys, time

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

print(f"{len(wrong)} wrong")
sys.exit(1 if wrong else 0)
