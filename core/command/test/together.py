#!/usr/bin/env python3
"""What only shows with real programs on a real disk: two commands at the same moment, and a folder that may not be written.

  python3 -I command/test/together.py PHYZOME EMPTY_FOLDER [ROUNDS]
"""
import fcntl, json, math, os, signal, struct, subprocess, sys, threading, time, wave

program, room = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
rounds = int(sys.argv[3]) if len(sys.argv) > 3 else 20
os.makedirs(room, exist_ok=True)
if os.listdir(room):
    sys.exit(f"{room} is not empty")
os.chdir(room)
wrong, made = {}, 0


def start(*words):
    return subprocess.Popen([program, *words, "--json"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)


def said(p):
    out, beside = p.communicate()
    try:
        a = json.loads(out)
    except ValueError:
        a = {"ok": False, "why": "no answer: " + (out + beside)[:200]}
    # What was said beside the answer, and whether that is one line.
    a["beside"], a["lines"] = beside, out.count("\n")
    return a


def run(*words):
    return said(start(*words))


def both(*commands):
    return [said(p) for p in [start(*c) for c in commands]]


def song(name):
    with open(name + "/song.json") as f:
        return json.load(f)


def fresh():
    global made
    made += 1
    name = f"s{made}"
    run("new", name, "--bars", "16")
    run("add", name, "round_bass", "--track", "bass", "--notes", "[[0,1,40,100],[4,1,43,90]]")
    return name


def beats(name, track="bass"):
    s = song(name)
    return {x[0] for x in s["lines"][s["parts"][track]["line"]]}


def judge(what, good, more=""):
    wrong.setdefault(what, [])
    if not good:
        wrong[what].append(str(more)[:300])


for folder, hz in (("one", 0.05), ("two", 0.08)):
    os.makedirs(folder)
    with wave.open(folder + "/voice.wav", "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(48000)
        w.writeframes(b"".join(struct.pack("<h", int(8000 * math.sin(i * hz))) for i in range(24000)))

for _ in range(rounds):
    n = fresh()
    a = both(["change", n, '{"add":"bass","note":[2,1,50,77]}'], ["copy-bars", n, "bass", "--bars", "1", "--to", "3"])
    judge("change and copy-bars", all(x["ok"] for x in a) and {2, 8} <= beats(n), (a, beats(n)))
    n = fresh()
    a = both(["copy-bars", n, "bass", "--bars", "1", "--to", "5"], ["copy-bars", n, "bass", "--bars", "1", "--to", "3"])
    judge("two copy-bars", all(x["ok"] for x in a) and {8, 16} <= beats(n), (a, beats(n)))
    n = fresh()
    a = both(["add", n, "evening_keys", "--track", "x"], ["add", n, "sunrise_pad", "--track", "x"])
    judge("two tracks of one name: the second is refused", sorted(x["ok"] for x in a) == [False, True], a)
    n = fresh()
    a = both(["add", n, "one/voice.wav", "--track", "eins"], ["add", n, "two/voice.wav", "--track", "zwei"])
    s = song(n)
    p = s["parts"]
    apart = all(x["ok"] for x in a) and {"eins", "zwei"} <= set(p) and p["eins"]["sound"] != p["zwei"]["sound"] and s["lines"][p["eins"]["line"]][0]["of"] != s["lines"][p["zwei"]["line"]][0]["of"]
    judge("two recordings", apart and run("check", n)["ok"] and len(os.listdir(n + "/song audio")) == 2, (a, p))
    n = fresh()
    a = both(["save-sound", n, "bass", n + ".json"], ["save-sound", n, "bass", n + ".json"])
    judge("two saved sounds of one name: the second is refused", sorted(x["ok"] for x in a) == [False, True], a)

n = fresh()
a = both(*[["change", n, json.dumps({"add": "bass", "note": [8 + i, 1, 40, 90]})] for i in range(12)])
judge("twelve at once", all(x["ok"] for x in a) and len(beats(n)) == 14, (a, beats(n)))

# A saved sound does not go where the song keeps its own things.
for own in ("song versions", "song audio"):
    os.makedirs(f"{n}/{own}", exist_ok=True)
    held = sorted(os.listdir(f"{n}/{own}"))
    a = run("save-sound", n, "bass", f"{n}/{own}/bass.json")
    judge(f"no saved sound in {own}", not a["ok"] and sorted(os.listdir(f"{n}/{own}")) == held, a)

# The song stays as it was when the finished file cannot be written.
os.makedirs("shut")
os.chmod("shut", 0o555)
before = open(n + "/song.json").read()
count = len(run("versions", n)["versions"])
a = run("finish", n, "shut/x.wav")
judge("finish into a folder that is shut", not a["ok"] and open(n + "/song.json").read() == before and len(run("versions", n)["versions"]) == count, a)
os.chmod("shut", 0o755)
a = run("finish", n, "f.wav")
judge("finish leaves nothing beside the file", a["ok"] and not [x for x in os.listdir(".") if x.startswith(".phyzome")], a)

# A recording that is refused leaves nothing behind, and one the song has no room for is refused at once.
def wav(path, seconds, channels=2):
    n = int(seconds * 48000) * channels * 2
    with open(path, "wb") as f:
        f.write(struct.pack("<4sI4s4sIHHIIHH4sI", b"RIFF", 36 + n, b"WAVE", b"fmt ", 16, 1, channels, 48000, 48000 * channels * 2, channels * 2, 16, b"data", n))
        f.write(struct.pack("<hh", 9000, -9000) * 2400)
        f.truncate(44 + n)


def audio(name):
    return sorted(os.listdir(name + "/song audio")) if os.path.isdir(name + "/song audio") else []


n = fresh()
wav("short.wav", 1)
was = open(n + "/song.json").read()
for what, more in [("a place that is none", ["--at", "-1"]), ("a track that is there", ["--track", "bass"]), ("behind any song", ["--at", "1e12"])]:
    a = run("add", n, "short.wav", *more)
    judge("a refused recording leaves nothing: " + what, not a["ok"] and audio(n) == [] and open(n + "/song.json").read() == was, [a, audio(n)])
wav("long.wav", 24 * 60)
a = run("add", n, "long.wav")
judge("a recording the song has no room for", not a["ok"] and "23 minutes" in a.get("limit", "") and audio(n) == [] and open(n + "/song.json").read() == was, [a, audio(n)])
wav("half.wav", 13 * 60)
a, b = run("add", n, "half.wav", "--track", "one_half"), run("check", n)
judge("one that fits", a["ok"] and b["ok"] and audio(n) == ["half.wav"], [a, b, audio(n)])
with open("half.wav", "r+b") as f: f.seek(44); f.write(b"\1\1")
a, b = run("add", n, "half.wav", "--track", "other_half"), run("check", n)
judge("and a second that does not", not a["ok"] and b["ok"] and audio(n) == ["half.wav"], [a, b, audio(n)])
os.chmod(n, 0o555)
a = run("add", n, "short.wav")
os.chmod(n, 0o755)
judge("a song that may not be written: the copy goes again", not a["ok"] and audio(n) == ["half.wav"], [a, audio(n)])
for f in ("long.wav", "half.wav", n + "/song audio/half.wav"): os.remove(f)

# Another program keeps the versions for three seconds, as one does on a slow disk: all that writes waits for it.
def held(name, seconds):
    f = open(name + "/song versions/versions.jsonl", "r+b")
    fcntl.flock(f, fcntl.LOCK_EX)
    return threading.Timer(seconds, f.close)


n = fresh()
for what in ("undo", "redo"):
    t = held(n, 3); t.start()
    a = run(what, n)
    t.join()
    judge(f"{what} waits for a program that is saving", a["ok"], a)
# The song is louder already, and then the file does not get its name: the song goes back, also behind one who saves for long.
for turn in range(10):
    n = fresh(); was = open(n + "/song.json").read(); os.mkdir(f"out{turn}")
    p = start("finish", n, f"out{turn}/f.wav")
    while p.poll() is None and open(n + "/song.json").read() == was: pass
    os.chmod(f"out{turn}", 0o555)
    t = held(n, 3); t.start()
    a = said(p); t.join(); os.chmod(f"out{turn}", 0o755)
    if not a["ok"]: break
judge("the song goes back although another program is saving", not a["ok"] and open(n + "/song.json").read() == was, a)

# Restore and the list of versions wait too.
n = fresh()
for words in (["versions", n], ["restore", n, "1"], ["render", n, "v.wav", "--version", "2"]):
    t = held(n, 3); t.start()
    a = run(*words)
    t.join()
    judge(f"{words[0]} waits for a program that is saving", a["ok"] and a["beside"].count("\n") == 1 and "another program is saving" in a["beside"], a)

# Held for longer than anybody waits: all give up after 20 seconds, say why, and leave nothing.
n = fresh(); os.mkdir("late"); was = open(n + "/song.json").read()
t = held(n, 26); t.start(); began = time.monotonic()
late = [["add", n, "one/voice.wav"], ["change", n, '{"set":"bpm","to":90}'], ["undo", n], ["restore", n, "1"], ["versions", n], ["finish", n, "late/f.wav"]]
ends = []


def waits(words):
    a = run(*words)
    ends.append((words[0], time.monotonic() - began, a))


all_ = [threading.Thread(target=waits, args=[w]) for w in late]
for x in all_: x.start()
for x in all_: x.join()
for what, after, a in ends:
    # finish has worked out the sound before it waits.
    judge(f"{what} gives up after 20 seconds", 15 < after < (24 if what == "finish" else 21), [after, a])
    judge(f"{what} says who is in the way, and waits with one line", not a["ok"] and "another program" in a["why"] and "wait until" in a["do"] and a["lines"] == 1 and a["beside"].count("\n") == 1, a)
judge("nothing is left of them", audio(n) == [] and os.listdir("late") == [] and open(n + "/song.json").read() == was, [audio(n), os.listdir("late")])
t.join()

# Stopped while they wait: nothing of theirs lies there.
for sign in (signal.SIGTERM, signal.SIGINT):
    n = fresh()
    t = held(n, 9); t.start()
    ps = [start("add", n, "one/voice.wav"), start("finish", n, "late/f.wav")]
    time.sleep(6)
    still = [p.poll() is None for p in ps]
    for p in ps: p.send_signal(sign); p.communicate()
    judge(f"stopped by {sign.name} while waiting", all(still) and audio(n) == [] and os.listdir("late") == [], [still, audio(n), os.listdir("late")])
    t.join()

# What a kill has left, the next finish there takes away; what somebody holds, and what is not surely ours, stays.
n = fresh()
left = {".phyzome-11-22.part": b"RIFF1234WAVE", ".phyzome-11-23.part": b"", ".phyzome-11-24.part": b"RIFF, and in use", ".phyzome-11-25.part": b"something else", ".phyzome-mine-1.part": b"RIFF"}
for name, b in left.items(): open("late/" + name, "wb").write(b)
os.symlink("../one/voice.wav", "late/.phyzome-11-26.part")
used = open("late/.phyzome-11-24.part"); fcntl.flock(used, fcntl.LOCK_EX)
a = run("finish", n, "late/f.wav")
judge("finish takes away what a kill has left, and only that", a["ok"] and sorted(os.listdir("late")) == [".phyzome-11-24.part", ".phyzome-11-25.part", ".phyzome-11-26.part", ".phyzome-mine-1.part", "f.wav"], [a, os.listdir("late")])
used.close()

# A song.json that leads out of its folder is not followed. A song's folder may be reached through a link, and song.json may be one that stays in it.
n = fresh(); os.mkdir("got"); os.symlink(f"../{n}/song.json", "got/song.json"); os.symlink(n, "way")
was, tempo = open(n + "/song.json").read(), '{"set":"bpm","to":%d}'
for at in ("got", "got/", "got/song.json"):
    a = run("change", at, tempo % 111)
    judge("a link out of the folder is refused, and the song behind it stays", not a["ok"] and "link" in a["why"] and os.path.realpath(n) in a["do"] and open(n + "/song.json").read() == was and os.listdir("got") == ["song.json"], a)
for i, at in enumerate(("way", "way/", "way/song.json")):
    a = run("change", at, tempo % (90 + i))
    judge("a song reached through a link to its folder is changed as ever", a["ok"] and song(n)["bpm"] == 90 + i, a)
a = run("render", n, "way/v.wav")
judge("a file goes into a folder reached through a link", a["ok"] and os.path.isfile(n + "/v.wav"), a)
os.rename(n + "/song.json", n + "/mine.json"); os.symlink("mine.json", n + "/song.json")
a = run("change", n, tempo % 99)
judge("a link that stays in the folder is followed, and stays a link", a["ok"] and json.load(open(n + "/mine.json"))["bpm"] == 99 and os.path.islink(n + "/song.json"), a)

# A disk without room: only with the folder of such a disk, which has to be nearly full, see FULL.
full = os.environ.get("FULL")
if full:
    os.chdir(full)
    a = run("new", "night")
    filler = open("filler", "wb")
    try:
        while True: filler.write(b"\0" * 4096); filler.flush()
    except OSError: pass
    try: filler.close()
    except OSError: pass
    a = run("add", "night", "round_bass", "--notes", json.dumps([[i * 0.01, 0.01, 40, 100] for i in range(3000)]))
    judge("a full disk is called so", not a["ok"] and "disk is full" in a["why"], a)
    os.chdir(room)

for what, list_ in wrong.items():
    print(f"{'WRONG' if list_ else 'good '} {what}" + (f": {len(list_)} times, first {list_[0]}" if list_ else ""))
sys.exit(1 if any(wrong.values()) else 0)
