#!/usr/bin/env python3
"""What the command line makes of every ready sound: silent renders into files, for the plugin to be held against.
references.py PHYZOME ready.json FOLDER      Writes FOLDER/ID.wav, and FOLDER/ID.notes: key, strength, frame of the start, frame of the end."""
import json, pathlib, shutil, subprocess, sys
phyzome, ready, out = sys.argv[1], json.load(open(sys.argv[2])), pathlib.Path(sys.argv[3])
shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True)
BPM, FRAMES = 120, 24000  # a beat is 24,000 frames, and an eighth of it 3,000; the notes lie on whole rows of 16
def run(*a):
    r = subprocess.run([phyzome, *a], capture_output=True, text=True)
    assert r.returncode == 0, (a[0], r.stdout[-400:], r.stderr[-400:])
    return r.stdout
for s in ready:
    song = out / s["id"]
    run("new", str(song)); run("add", str(song), s["id"])
    v = json.loads((song / "song.json").read_text())
    (part, body), = v["parts"].items()
    sound = v["sounds"][body["sound"]]
    if "kit" in sound: keys = [int(k) for k in sorted(sound["kit"], key=int)][:6]
    else:
        lo, hi = int(s["low"]), int(s["high"]); mid = (lo + hi) // 2
        keys = [mid, min(hi, mid + 4), min(hi, mid + 7), max(lo, mid - 12), mid, min(hi, mid + 12)]
    soft = 0.6 if s["id"] in ("wood_kick", "wood_snare") else 1  # struck hard, or three at once, these go over the top: there a file is cut off and the plugin turns down
    notes = [[i * 0.5 + (0.04 if i % 2 else 0), [0.4, 0.9, 0.2, 1.4][i % 4], k, round([100, 40, 127, 75][i % 4] * soft)] for i, k in enumerate(keys)] + ([[4, 2, keys[0], round(110 * soft)]] if s.get("alone") or s["kind"] == "Drums" else [[4, 2, keys[0], round(110 * soft)], [4, 2, keys[1], 90], [4, 2, keys[2], 60]])
    run("change", str(song), json.dumps({"set": f"=lines.{body['line']}", "to": notes}), json.dumps({"set": "beats", "to": 16}))
    # A player's timing is for notes that are written down; who plays the plugin has it already.
    if "hands" in sound: run("change", str(song), json.dumps({"set": f"sounds.{body['sound']}.hands", "to": 0}))
    run("render", str(song), str(out / f"{s['id']}.wav"))
    (out / f"{s['id']}.notes").write_text("".join(f"{n[2]} {n[3]} {round(n[0] * FRAMES)} {round((n[0] + n[1]) * FRAMES)}\n" for n in notes))
    if "tempo" in s["preset"] or s["id"] in ("outer_hatch", "deep_kit"):  # once more at another tempo, 28,800 frames a beat
        slow = [[b, 0.5, keys[b % 3], 100 - b] for b in range(1, 9)]
        run("change", str(song), json.dumps({"set": f"=lines.{body['line']}", "to": slow}), json.dumps({"set": "bpm", "to": 100}))
        run("render", str(song), str(out / f"{s['id']}@100.wav"))
        (out / f"{s['id']}@100.notes").write_text("".join(f"{n[2]} {n[3]} {round(n[0] * 28800)} {round((n[0] + n[1]) * 28800)}\n" for n in slow))
    run("save-sound", str(song), part, str(out / f"{s['id']}.json"))
    shutil.rmtree(song)
print("references:", len(ready))
