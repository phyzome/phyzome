#!/usr/bin/env python3
"""New, the first parts, Undo to the empty song, a name, a copy and Lock, by a written hand; then reads the files.

    scripts/check-new.py PROGRAM [PICTURES]

Silent and without a window, on copies, begun from a song.
"""
import json, os, shutil, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from window_try_places import closed

program = os.path.abspath(sys.argv[1])
pictures = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else None
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
tmp = tempfile.mkdtemp(prefix="new-")
wrong, tried = [], 0


def need(ok, words):
    global tried
    tried += 1
    if not ok: wrong.append(words)


def run(song, size, lines):
    hand = os.path.join(tmp, "hand.txt")
    open(hand, "w").write("\n".join(closed(["wait 300"] + lines + ["wait 300", "state end"], size)) + "\n")
    out = subprocess.run([program, song, "--size", size, "--no-device", "--hand", hand], capture_output=True, text=True, timeout=600)
    if out.returncode or "state\tend" not in out.stdout: sys.exit(f"the program stopped: {out.stdout[-300:]} {out.stderr[-300:]}")
    rows = [q.split("\t") for q in out.stdout.splitlines()]
    return {f[1]: f for f in rows if f[0] == "state"}, [f for f in rows if f[0] == "menu"], out.stdout


def parts(path): return list(json.load(open(path))["parts"])


for form in ("new",):
    for size in ("1440x900", "900x600"):
        who = f"{form} {size}"
        at = os.path.join(tmp, f"{form}-{size}"); os.mkdir(at)
        first = os.path.join(at, "first.json")
        shutil.copy(os.path.join(root, "tests/studio", "new-song.json"), first)
        before = open(first).read()
        shot = [f"picture {pictures}/{form}-{size}-empty.png"] if pictures else []
        shot3 = [f"picture {pictures}/{form}-{size}-three.png"] if pictures else []
        got, said, text = run(first, size, [f"menu New = {at}/mine", "wait 500", "state empty"] + shot + [
            "key space", "wait 400", "state plays", "key space", "key p", "key enter", "key m", "key q", "wait 200", "state keys",
            "menu Name This Version = nothing yet", "wait 200", f"menu Save a Copy = {at}/twin", "wait 200",
            "menu New MIDI Track", "wait 300", "menu Sound/Bass", "wait 300", "state one", "menu New MIDI Track", "wait 300", "menu Sound/Pad", "wait 300", "menu New MIDI Track", "wait 300", "menu Sound/Kick", "wait 300", "state three"] + shot3 + [
            "menu Lock", "wait 200", "menu ?", "menu Rename Track", "menu Lock", "wait 200",
            *["menu Undo", "wait 200"] * 8, "wait 100", "state back", "key space", "wait 400", "state goes", "key space",
            *["menu Redo", "wait 200"] * 2, "state again", "key enter", "wait 500", "state open", "menu Delete Track", "wait 300", "state gone", "menu Undo", "wait 300"])
        seen = [got[q][3] for q in ("empty", "keys", "one", "three", "back", "again", "gone", "end")]
        need(seen == ["-", "-", "bass", "kick", "-", "bass", "-", "bass"], f"{who}: the picked parts are {seen}")
        need(got["plays"][6] == "playing" and got["goes"][6] == "playing" and got["goes"][7] != got["back"][7] and got["keys"][2] == "song" and got["open"][2] == "window" and got["gone"][2] == "song", f"{who}: {got['plays'][:8]} {got['keys'][:4]} {got['open'][:4]} {got['gone'][:4]}")
        # A locked track keeps its name: that one item is grey.
        need([f[1:3] for f in said if f[2] != "done"] == [["Rename Track", "grey"]], f"{who}: {[f for f in said if f[2] != 'done']}")
        need([f.split("\t")[6] for f in text.splitlines() if f.startswith("Track\t47\tLock")] == ["1"], f"{who}: Lock has no tick")
        need(parts(f"{at}/mine/song.json") == ["bass"] and parts(f"{at}/twin/song.json") == ["empty"], f"{who}: the files hold {parts(f'{at}/mine/song.json')} and {parts(f'{at}/twin/song.json')}")
        need(open(first).read() == before, f"{who}: the song left behind is another")
        out = subprocess.run([program, f"{at}/twin/song.json", "--no-device", "--size", size, "--picture", os.path.join(tmp, "e.png")], capture_output=True, text=True)
        need(out.returncode == 0 and "parts=0" in out.stdout, f"{who}: a picture of the empty song: {out.stderr[-200:]}")
        got, _, _ = run(f"{at}/twin/song.json", size, ["menu Undo", "state still", "menu New MIDI Track", "wait 300", "menu Sound/Hat", "wait 300"])
        need(got["still"][3] == "-" and got["end"][3] == "hat" and parts(f"{at}/twin/song.json") == ["hat"], f"{who}: the copy opened again")
shutil.rmtree(tmp)
for w in wrong: print(w)
print("ok" if not wrong else "wrong", f"{tried - len(wrong)} of {tried}")
sys.exit(1 if wrong else 0)
