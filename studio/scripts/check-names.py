#!/usr/bin/env python3
"""The song's name, its versions and what cannot be saved, by a written hand; then reads the files.

    scripts/check-names.py PROGRAM [PICTURES]

Silent, without a window and a device, on copies in a folder of its own. The Mac's own panels are not opened, only answered.
"""
import fcntl, json, os, shutil, subprocess, sys, tempfile, threading, time, wave

program = os.path.abspath(sys.argv[1])
shots = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else None
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = os.path.realpath(tempfile.mkdtemp(prefix="names-"))
wrong, tried = [], 0
TAKE = ["menu New Audio Track", "wait 400", "menu Microphone/Made-up interface, Input 1", "wait 300", "key escape", "wait 200", "press the record button"]
STEP = ["menu New MIDI Track", "wait 400"]


def need(ok, words):
    global tried
    tried += 1
    if not ok: wrong.append(words)


def bed(name, called="New Song"):
    at = os.path.join(tmp, name); os.makedirs(os.path.join(at, called))
    song = json.load(open(os.path.join(root, "tests/studio/new-song.json")))
    song["title"] = called
    json.dump(song, open(os.path.join(at, called, "song.json"), "w"))
    return at


def run(at, lines, called="New Song"):
    hand = os.path.join(tmp, "hand.txt"); open(hand, "w").write("\n".join(["wait 400"] + lines + ["wait 300", "state end"]) + "\n")
    env = dict(os.environ, HOME=tmp, PHYZOME_SONGS_FOLDER="names check")
    out = subprocess.run([program, os.path.join(at, called, "song.json"), "--pretend-card", "--quiet", "--size", "1440x900", "--hand", hand], capture_output=True, text=True, timeout=240, env=env)
    if out.returncode: wrong.append(f"{os.path.basename(at)}: ended with {out.returncode}: {out.stderr[-300:]}")
    rows = [q.split("\t") for q in out.stdout.splitlines()]
    return {f[1]: f[-1] for f in rows if f[0] == "state"}, rows


def shot(name): return [f"picture {shots}/{name}.png"] if shots else []
def read(at, called): return json.load(open(os.path.join(at, called, "song.json")))
def files(at): return sorted(os.path.relpath(os.path.join(p, f), at) for p, _, fs in os.walk(at) for f in fs if not f.startswith("."))
def names(at): return sorted(q for q in os.listdir(at) if not q.startswith("."))
def log(at, called): return [json.loads(q) for q in open(os.path.join(at, called, "song versions/versions.jsonl"))]
def asked(rows): return [f[1:] for f in rows if f[0] == "panel" and f[1] != "open"]
def grey(rows, title): return [f[5] == "0" for f in rows if f[0] == "File" and f[2] == title]


# The first Save asks, Cancel (no answer) changes nothing, and the name is the song's everywhere; a later Save only saves.
at = bed("first")
said, rows = run(at, STEP + ["menu Save", "wait 300", "state asked", f"menu Save = {at}/Märzregen", "wait 1500", "state named"] + shot("named") + ["menu Save", "wait 500", "state saved", "menu Undo", "wait 400"])
panels = asked(rows)
need(panels == [["New Song", at]], f"first: the panel was asked {panels}")
need(said.get("named") == "Named Märzregen" and said.get("saved", "").startswith("Saved as version"), f"first: {said}")
need(names(at) == ["Märzregen"], f"first: there is {names(at)}")
now, was = read(at, "Märzregen"), json.load(open(os.path.join(root, "tests/studio/new-song.json")))
need(now["parts"] == was["parts"], "first: one Undo does not take back the step before the name")

# With a take: sound, versions and look go along, and the take plays on.
at = bed("take")
said, rows = run(at, TAKE + ["wait 2500", "menu ?", f"menu Save = {at}/While It Runs", "wait 300", "state runs", "press the record button", "wait 1500", "state kept"])
need(grey(rows, "Rename…") == [True], f"take: Rename is not grey while it runs: {grey(rows, 'Rename…')}")
need(said.get("runs", "").startswith("Not named: a take is running") and names(at) == ["New Song"] and read(at, "New Song").get("recordings"), f"take: {names(at)} {said}")
had = {f: open(os.path.join(at, "New Song", f), "rb").read() for f in files(os.path.join(at, "New Song"))}
said, _ = run(at, [f"menu Rename = {at}/Sung", "wait 1500", "key space", "wait 1000", "state plays", "key space"])
got = {f: open(os.path.join(at, "Sung", f), "rb").read() for f in files(os.path.join(at, "Sung"))} if names(at) == ["Sung"] else {}
need(got and all(got.get(f) == t for f, t in had.items() if f.endswith(".wav")) and got["song versions/versions.jsonl"].startswith(had["song versions/versions.jsonl"]), f"take: after the name there is {names(at)} {list(got)}")
need(got and "missing" not in str(said), f"take: {said}")

# Steps of the same moment are in it, and playing does not stop it.
at = bed("busy")
said, _ = run(at, ["key space", "wait 300", "menu New MIDI Track", "wait 300", "menu Rename Track", "wait 100", *[f"key {c}" for c in "zebra"], "key enter", f"menu Rename = {at}/Later", "wait 1500"])
need(names(at) == ["Later"] and "zebra" in read(at, "Later")["parts"], f"busy: {names(at)} {said}")

# Solo, Loop and Metronome stand as they stood, and the export after it knows of the Solo.
at = bed("stands")
_, rows = run(at, ["press solo kick", "wait 200", "menu Metronome", "menu Loop", "wait 200", "menu ?", f"menu Rename = {at}/Stood", "wait 1500", "menu ?", "menu Export Song", "wait 200"])
ticks = [[f[2] for f in rows if len(f) > 6 and f[0] in ("Play", "Track") and f[1] == n] and [f[6] for f in rows if len(f) > 6 and f[0] in ("Play", "Track") and f[2] == w] for n, w in (("75", "Metronome"),)][0]
need(ticks == ["1", "1"] and "Only what you hear now: kick" in str(asked(rows)), f"stands: {ticks} {asked(rows)}")

# What cannot be: taken, no right to write, nowhere, a song without a folder of its own, two songs in one.
at = bed("cannot"); os.mkdir(at + "/Taken"); open(at + "/Taken/mine", "w").write("x"); os.mkdir(at + "/Shut"); os.chmod(at + "/Shut", 0o555)
said, _ = run(at, [f"menu Rename = {at}/Taken", "wait 1500", "state taken", f"menu Rename = {at}/Shut/It", "wait 1500", "state shut", f"menu Rename = {at}/nowhere/It", "wait 1500", "state nowhere"] + STEP + ["state after"])
os.chmod(at + "/Shut", 0o755)
need(all(said.get(q, "").startswith("Not named: ") for q in ("taken", "shut", "nowhere")), f"cannot: {said}")
need(names(at) == ["New Song", "Shut", "Taken"] and os.listdir(at + "/Taken") == ["mine"] and len(read(at, "New Song")["parts"]) == len(was["parts"]) + 1, f"cannot: {files(at)}")
at = bed("loose"); open(at + "/New Song/second.json", "w").write("{}")
_, rows = run(at, ["menu ?", "menu Save", "wait 300", "state save"])
need(grey(rows, "Rename…") == [True] and not asked(rows), "loose: a folder with two songs can be renamed")

# Only capital letters.
at = bed("case", "Rain")
run(at, [f"menu Rename = {at}/RAIN", "wait 1500"], "Rain"); need(names(at) == ["RAIN"], f"case: {names(at)}")

# Versions: named ones first, one is opened, the song from before is kept, one Undo brings it back.
at = bed("versions", "Mine")
said, rows = run(at, STEP + ["menu Name This Version = first good one", "wait 400"] + STEP + STEP + ["menu ?"], "Mine")
rowed = [f for f in rows if f[0] == "File" and f[2].startswith("Versions/") and f[1] != "0"]
need(rowed and rowed[0][2].startswith("Versions/First good one, ") and len(rowed) >= 4, f"versions: {[f[2] for f in rowed]}")
full, count = open(at + "/Mine/song.json").read(), len(log(at, "Mine"))
if rowed:
    said, rows = run(at, [f"menu {rowed[0][2]}", "wait 600", "state opened", "menu ?"] + shot("version") + ["menu Undo", "wait 500", "state back"], "Mine")
    need(said.get("opened", "").startswith("Opened: First good one") and [f[2] for f in rows if f[0] == "File" and f[2].startswith("Versions/") and f[6] == "1"] == [rowed[0][2]], f"versions: {said}")
    need(open(at + "/Mine/song.json").read() == full and len(log(at, "Mine")) == count + 2, "versions: Undo does not bring back the song from before")

# Quit and Open while the last step cannot be written: once it stays and says so, asked again it goes.
at = bed("shut", "Mine"); song = at + "/Mine/song.json"; before = open(song, "rb").read(); os.makedirs(at + "/Next"); shutil.copy(song, at + "/Next/song.json")
os.chmod(song, 0o444)
said, _ = run(at, [f"menu Rename = {at}/Other", "wait 1500", "state shut"], "Mine")
need(names(at) == ["Mine", "Next"] and said.get("shut", "").startswith("Not named: nothing can be written"), f"shut: named all the same: {said}")
said, _ = run(at, ["menu Rename Track", "wait 100", *[f"key {c}" for c in "zebra"], "quit", "wait 500", "state stays", "quit", "wait 500", "state never"], "Mine")
need("Close again to go without it. " in said.get("stays", "") and "write-protected" in said["stays"] and "never" not in said, f"shut: {said}")
said, _ = run(at, ["menu Rename Track", "wait 100", *[f"key {c}" for c in "zebra"], "key enter", "state said", f"menu Open = {at}/Next/song.json", "wait 1000"], "Mine")
need("zebra" not in str(read(at, "Next")) and open(song, "rb").read() == before and "write-protected" in said.get("said", ""), f"shut: another song opened: {said}")
os.chmod(song, 0o644)

# A step or an Undo, and then Quit or Open: in the same round, or in the one behind it. Saved it is there; where it cannot be, the song
# stays open once and says so, and asked again it goes.
for lock in (False, True):
    for step, count in (("menu New MIDI Track", 1), ("menu Undo", -1), ("key cmd+z", -1)):
        for goes, round_ in (("quit", False), ("quit", True), ("open", False), ("open", True)):
            called = f"leave{lock}{step[-2:]}{goes}{round_}"; at = bed(called, "Mine"); song = at + "/Mine/song.json"
            os.makedirs(at + "/Next"); shutil.copy(song, at + "/Next/song.json"); run(at, STEP, "Mine"); had = len(read(at, "Mine")["parts"])
            go = "quit" if goes == "quit" else f"menu Open = {at}/Next/song.json"
            os.chmod(song, 0o444 if lock else 0o644)
            said, rows = run(at, (["together", step, go, "apart"] if round_ else [step, go]) + ["wait 1000", "state one", go, "wait 1000", "state two"], "Mine")
            os.chmod(song, 0o644); what = f"leave: {'locked' if lock else 'free'}, {step}, {goes}, {'at once' if round_ else 'after it'}: {said}"
            need(len(read(at, "Mine")["parts"]) == had + (0 if lock else count) and len(read(at, "Next")["parts"]) == len(was["parts"]), "not saved, or in the wrong song, " + what)
            need(("write-protected" in said.get("one", "") and ("Close" if goes == "quit" else "Open") + " again to go" in said["one"]) == lock, what)
            need("two" not in said if goes == "quit" else "again to go" not in said.get("two", ""), what)

# Something that is no song of today comes into the place of the open one: it gets no name, nothing moves and the window stays. R brings the
# song back, and then it can be named.
def comes(at, text):
    for _ in range(6000):
        if os.path.exists(at + "/now.png"): break
        time.sleep(0.01)
    song = at + "/New Song/song.json"; shutil.copy(song, at + "/was"); open(song + ".n", "w").write(text); os.replace(song + ".n", song); open(at + "/lies", "w").close()
NO = "Not named: put your song back first (R)"
for kind in ("early", "half"):
    for road in ("Rename", "Save"):
        at = bed(f"over-{kind}-{road}"); whole = open(at + "/New Song/song.json").read()
        lies = open(os.path.join(root, "tests/studio/song.json")).read() if kind == "early" else whole[:len(whole) // 2]
        other = threading.Thread(target=comes, args=(at, lies)); other.start()
        said, rows = run(at, STEP + [f"picture {at}/now.png", f"until {at}/lies", f"menu {road} = {at}/Mine", "wait 100", "state first", f"menu {road}", "wait 300"] + ["wait 100", "hang 1000"] * 4
                         + ["menu Rename", "wait 100", "state asked", f"menu {road} = {at}/Mine", "wait 1500", "state late", "key r", "wait 500", "state back", f"menu {road} = {at}/Mine", "wait 1500", "state named"])
        other.join(); what = f"{kind}, {road}: {said}"
        # The window may find the file in that very moment and say so over the answer to the first.
        need((said.get("first") == NO or said.get("first", "").startswith("The file ")) and said.get("asked") == NO and said.get("late") == NO, "named over something else, " + what)
        need(not asked(rows), f"over: the panel was asked, {what} {asked(rows)}")
        need(said.get("back", "").startswith("Your song is back") and said.get("named") == "Named Mine" and names(at) == ["Mine", "lies", "now.png", "was"], f"not named after it was put back, {what} {names(at)}")
        beside = at + f"/Mine/song {'early' if kind == 'early' else 'broken'}.json"
        need(os.path.exists(beside) and open(beside).read() == lies, "what lay there is not kept, " + what)
        need(names(at) == ["Mine", "lies", "now.png", "was"] and read(at, "Mine")["parts"] == json.load(open(at + "/was"))["parts"], "the song is not the one from before, " + what)

# Another program sets the same thing in the very round of the step and of Quit: its song stays, and the bar still says how to go.
at = bed("clash", "Mine"); song = at + "/Mine/song.json"
def sets():
    for _ in range(6000):
        if os.path.exists(at + "/now.png"): break
        time.sleep(0.01)
    q = read(at, "Mine"); q["parts"]["drums"]["mute"] = True; q["bpm"] = 101
    json.dump(q, open(at + "/new.json", "w")); os.replace(at + "/new.json", song); open(at + "/set", "w").close()
t = threading.Thread(target=sets); t.start()
said, _ = run(at, [f"picture {at}/now.png", "together", f"until {at}/set", "menu Mute", "quit", "apart", "wait 600", "state one", "quit", "wait 300", "state two"], "Mine")
t.join()
need("Close again to go" in said.get("one", "") and "two" not in said and read(at, "Mine")["bpm"] == 101 and read(at, "Mine")["parts"]["drums"].get("mute") is True, f"clash: {said}")

# Another song was picked just before Quit: Studio closes and opens none. With a step that is not saved it stays in this song.
for lock in (False, True):
    at = bed(f"openquit{lock}", "Mine"); song = at + "/Mine/song.json"; os.makedirs(at + "/Next"); shutil.copy(song, at + "/Next/song.json"); os.chmod(song, 0o444 if lock else 0o644)
    said, _ = run(at, ["together", *STEP[:1], f"menu Open = {at}/Next/song.json", "quit", "apart", "wait 1500", "state one", *STEP[:1], "wait 300", "quit", "wait 1000", "quit", "wait 1000", "state two"], "Mine")
    os.chmod(song, 0o644)
    need(("one" in said) == lock and (not lock or "Close again to go" in said["one"]) and "two" not in said and len(read(at, "Next")["parts"]) == len(was["parts"]), f"open and quit, {'locked' if lock else 'free'}: {said}")

def when(at, *steps):
    """Between two marks of the hand: ("mark", what is done then)."""
    def goes():
        for mark, does in steps:
            for _ in range(6000):
                if os.path.exists(f"{at}/{mark}.png"): break
                time.sleep(0.01)
            does(); open(f"{at}/{mark}.done", "w").close()
    t = threading.Thread(target=goes); t.start(); return t
def mark(at, name): return [f"picture {at}/{name}.png", f"until {at}/{name}.done"]

# A take that was refused once and got in later: nothing is missing, and Quit goes at once.
at = bed("later", "Mine")
t = when(at, ("sung", lambda: os.chmod(at + "/Mine", 0o555)), ("refused", lambda: os.chmod(at + "/Mine", 0o755)))
said, _ = run(at, TAKE + ["wait 4000"] + mark(at, "sung") + ["press the record button", "wait 300", "state tried"] + mark(at, "refused") + ["wait 8000", "state in", "quit", "wait 1000", "state never"], "Mine"); t.join()
need("write-protected" in said.get("tried", "") and len(read(at, "Mine").get("recordings", {})) == 1 and "in" in said and "never" not in said, f"later: {said}")

# The take waits for Retry and another program holds the versions: the first close says so, the second goes. A step made between the two is said before anybody goes without it.
at = bed("retry", "Mine"); held = []
def away():
    d = [q for q in os.listdir(at + "/Mine") if os.path.isdir(f"{at}/Mine/{q}") and q != "song versions"][0]; os.rename(f"{at}/Mine/{d}", at + "/gone")
def holds():
    f = open(at + "/Mine/song versions/versions.jsonl"); fcntl.flock(f, fcntl.LOCK_EX); held.append(f)
t = when(at, ("sung", away), ("stuck", holds))
said, _ = run(at, TAKE + ["wait 4000"] + mark(at, "sung") + ["press the record button", "wait 1500", "state stuck"] + mark(at, "stuck") + ["quit", "wait 700", "state held", "menu Mute", "quit", "wait 7000", "state more", "quit", "wait 2500", "state never"], "Mine"); t.join()
for f in held: f.close()
need("press Retry" in said.get("stuck", "") and "may be lost" in said.get("held", "") and "take and 1 step" in said.get("more", "") and "never" not in said, f"retry: {said}")

# Closed while the take cannot get into the song yet: the bar says that Studio waits for it, and then what is to be done.
at = bed("waits", "Mine")
def locks():
    for _ in range(6000):
        if os.path.exists(at + "/sung.png"): break
        time.sleep(0.01)
    os.chmod(at + "/Mine", 0o555); open(at + "/locked", "w").close()
t = threading.Thread(target=locks); t.start()
said, _ = run(at, TAKE + ["wait 4000", f"picture {at}/sung.png", f"until {at}/locked", "press the record button", "wait 100", "quit", "wait 100", "state waits", "wait 9000", "state stuck", "together", "menu Mute", "quit", "apart", "wait 1500", "state more", "quit", "wait 1500", "state never"], "Mine")
t.join(); os.chmod(at + "/Mine", 0o755)
need(said.get("waits") == "The take is still being kept. Studio closes after it" and said.get("stuck", "").startswith("The take is not in the song") and said.get("more", "").startswith("The take and 1 step are not in the song") and "never" not in said, f"waits: {said}")

# Seventy files into a song with room for three: the bar counts them all at the end.
at = bed("many", "Mine"); room = 32 - len(was["parts"]); many = []
for k in range(70):
    many.append(f"{at}/s{k:02d}.wav"); w = wave.open(many[-1], "wb"); w.setparams((1, 2, 48000, 0, "NONE", "")); w.writeframes(b"".join(((i * (k + 3) % 200 - 100) * 50).to_bytes(2, "little", signed=True) for i in range(4800))); w.close()
said, _ = run(at, ["together"] + [f"menu Bring In Audio = {f}" for f in many] + ["apart"] + sum([["hang 300", "wait 160", f"state {k}"] for k in range(60)], []), "Mine")
need(len(read(at, "Mine")["parts"]) == 32 and f"{room} came in, {70 - room} did not: a song has room for 32 tracks" in said.values(), f"many: {sorted(set(said.values()))}")

# What an export that was cut off has left for this very file goes with the next one.
at = bed("left", "Mine")
old, other, fresh = at + "/.Out.wav.blood-tmp-999999-1", at + "/.Else.wav.blood-tmp-999999-1", at + "/.Out.wav.blood-tmp-999998-2"
for f in (old, other, fresh): open(f, "w").write("half")
for f in (old, other): os.utime(f, (1e9, 1e9))
run(at, [f"menu Export Song = {at}/Out.wav", f"until {at}/Out.wav", "wait 500"], "Mine")
need(os.path.exists(at + "/Out.wav") and not os.path.exists(old) and os.path.exists(other) and os.path.exists(fresh), f"left: {sorted(os.listdir(at))}")

shutil.rmtree(tmp)
for w in wrong: print("WRONG ", w)
print(f"{'wrong' if wrong else 'ok'}: {tried} looked at")
sys.exit(1 if wrong else 0)
