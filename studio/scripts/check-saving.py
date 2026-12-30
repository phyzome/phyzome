#!/usr/bin/env python3
"""A name that is being typed when the window closes, a file another program left broken, a song that cannot be saved, and a song from an early
PHYZOME, which is not opened wherever it comes from; by a written hand.

    scripts/check-saving.py PROGRAM [PICTURES]
"""
import json, os, shutil, subprocess, sys, tempfile, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import watched

program = os.path.abspath(sys.argv[1])
shots = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else None
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp(prefix="saving-")
wrong = []


def run(name, form, lines, meanwhile=None, before=None):
    at = os.path.join(tmp, f"{name}-{form}"); os.mkdir(at)
    song = os.path.join(at, "song.json"); shutil.copy(os.path.join(root, "tests/studio", form + ".json"), song)
    if before: before(at, song)
    hand = os.path.join(at, "hand.txt"); open(hand, "w").write("\n".join(["wait 300"] + lines) + "\n")
    t = threading.Thread(target=meanwhile, args=(at, song)) if meanwhile else None
    if t: t.start()
    out = watched.run([program, song, "--size", "1440x900", "--no-device", "--hand", hand], timeout=120)
    if t: t.join()
    if out.returncode: wrong.append(f"{name} {form}: {out.stderr[-200:]}")
    return song, out.stdout


for form in ("new-song",):
    song, _ = run("name", form, ["menu Rename Track", "wait 100", *[f"key {c}" for c in "zebra"], "wait 100", "quit"])
    if "zebra" not in open(song).read(): wrong.append(f"{form}: the name that was typed is lost")

    def breaks(at, song):
        while not os.path.exists(at + "/now"): time.sleep(0.02)
        text = open(song).read(); open(at + "/was", "w").write(text)
        open(song + ".n", "w").write(text[:len(text) // 2]); os.replace(song + ".n", song); open(at + "/broken", "w").close()
    at = os.path.join(tmp, f"broken-{form}")
    song, said = run("broken", form, [f"picture {at}/now", f"until {at}/broken"] + ["wait 100", "hang 1000"] * 4 + ["wait 300"] + ([f"picture {shots}/broken-{form}.png"] if shots else []) + ["key r", "wait 300", "state end"], breaks)
    if open(song).read() != open(at + "/was").read(): wrong.append(f"{form}: the open song was not put back: {[q for q in said.splitlines() if q.startswith('state')]}")

# Beside this song lies a link where its versions belong: it cannot be saved. The bar says so at the start, before anything is done, and after a step.
def dangling(at, song): os.symlink("nowhere", os.path.join(at, "song versions"))
song, said = run("trouble", "new-song", ["state start", "menu Rename Track", "wait 100", *[f"key {c}" for c in "zebra"], "key enter", "wait 300", "state step"], before=dangling)
for q in ("start", "step"):
    line = next((l for l in said.splitlines() if l.startswith(f"state\t{q}\t")), "")
    if "The song cannot be saved until" not in line: wrong.append(f"a song that cannot be saved says nothing of it ({q}): {line[-200:]}")
if "zebra" in open(song).read(): wrong.append("a song whose versions cannot be kept was saved all the same")

# A song from an early PHYZOME is not opened, the reason is said, and its folder stays as it is: from the Terminal, by Open, at the start, and over the open song.
SAYS = "Not opened: this song is from an early PHYZOME, in a form Studio no longer reads. The file is unchanged."
early, new = (os.path.join(root, "tests/studio", q) for q in ("song.json", "new-song.json"))


def folder(at, song):
    os.makedirs(at); shutil.copy(song, at + "/song.json"); return at


def seen(at):
    got = {}
    for p, ds, fs in os.walk(at):
        for q in ds + fs:
            f = os.path.join(p, q); s = os.lstat(f)
            got[os.path.relpath(f, at)] = (s.st_mtime_ns, s.st_mode, open(f, "rb").read() if q in fs else sorted(os.listdir(f)))
    return got


def line_of(said, name): return next((l for l in said.splitlines() if l.startswith(f"state\t{name}\t")), "")
def started(what, lines, env=None):
    hand = os.path.join(tmp, "hand.txt"); open(hand, "w").write("\n".join(["wait 300"] + lines) + "\n")
    return watched.run([program, *what, "--size", "1440x900", "--no-device", "--hand", hand], timeout=120, env=env)


mine = folder(tmp + "/early/Mine", early); os.mkdir(mine + "/song versions"); open(mine + "/song versions/versions.jsonl", "w").write("{}\n")
was = seen(tmp + "/early")
out = started([mine + "/song.json"], ["state end"])
if out.returncode == 0 or SAYS not in out.stderr or "state" in out.stdout: wrong.append(f"an early song from the Terminal: {out.returncode} {out.stdout[-200:]} {out.stderr[-300:]}")
other = folder(tmp + "/other/Now", new)
out = started([other + "/song.json"], [f"menu Open… = {mine}/song.json", "wait 500", "state end"] + ([f"picture {shots}/early-open.png"] if shots else []))
if out.returncode or SAYS not in line_of(out.stdout, "end"): wrong.append(f"an early song by Open: {line_of(out.stdout, 'end')[-300:]} {out.stderr[-200:]}")
if seen(tmp + "/early") != was: wrong.append("an early song that was not opened, or its folder, is changed")

# At the start of the app: the last song is an early one. Another opens, and the bar names the one it left.
songs = tmp + "/songs"; folder(songs + "/Now", new); time.sleep(0.05); folder(songs + "/My First", early); os.utime(songs + "/My First/song.json")
first = seen(songs + "/My First")
out = started([], ["state start"] + ([f"picture {shots}/early-start.png", "wait 100"] if shots else []), {"HOME": tmp, "PHYZOME_APP": "silent", "PHYZOME_SONGS": songs, "PATH": "/usr/bin:/bin"})
if out.returncode or "Not opened: My First is from an early PHYZOME, in a form Studio no longer reads. The file is unchanged." not in line_of(out.stdout, "start"): wrong.append(f"an early song was the last one: {line_of(out.stdout, 'start')[-300:]} {out.stderr[-200:]}")
if seen(songs + "/My First") != first: wrong.append("the last song, an early one, or its folder is changed by the start")
# Only early ones there, and the Mac has forgotten which was the last: a new song opens, and the bar says it too.
songs = tmp + "/only"; folder(songs + "/My First", early)
out = started([], ["state start"], {"HOME": tmp + "/nobody", "PHYZOME_APP": "silent", "PHYZOME_SONGS": songs, "PATH": "/usr/bin:/bin"})
if out.returncode or "Not opened: My First is from an early PHYZOME" not in line_of(out.stdout, "start") or not os.path.exists(songs + "/New Song/song.json"): wrong.append(f"only early songs: {line_of(out.stdout, 'start')[-300:]} {out.stderr[-200:]}")


# Another program puts one over the open song: said at once, asked after three seconds, and R puts the open one back.
def ages(at, song):
    while not os.path.exists(at + "/now"): time.sleep(0.02)
    shutil.copy(song, at + "/was"); shutil.copy(early, song + ".n"); os.replace(song + ".n", song); open(at + "/early", "w").close()
at = os.path.join(tmp, "early-new-song")
song, said = run("early", "new-song", [f"picture {at}/now", f"until {at}/early", "wait 600", "state soon"] + ["wait 100", "hang 1000"] * 4 + ["wait 300"] + ([f"picture {shots}/early-over.png"] if shots else []) + ["key r", "wait 300", "state end"], ages)
if "The file is now a song from an early PHYZOME. Studio cannot read it" not in line_of(said, "soon"): wrong.append(f"an early song over the open one is not named: {line_of(said, 'soon')[-300:]}")
if open(at + "/song early.json", "rb").read() != open(early, "rb").read() or "The early song is kept beside it: song early.json" not in line_of(said, "end"): wrong.append(f"an early song over the open one is not kept under its name: {line_of(said, 'end')[-300:]}")
if open(song).read() != open(at + "/was").read(): wrong.append(f"an early song over the open one: it was not put back: {line_of(said, 'end')[-300:]}")

shutil.rmtree(tmp)
for w in wrong: print(w)
print("ok" if not wrong else "wrong")
sys.exit(1 if wrong else 0)
