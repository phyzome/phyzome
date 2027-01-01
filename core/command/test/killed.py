#!/usr/bin/env python3
"""Kills phyzome while it saves, with SIGKILL or, on Windows, with TerminateProcess, at every kind of moment, and looks at what is left: the song
is whole and is the one before or the one after, every version that was there is still there, and the next command works without mending anything by
hand. Where there is strace (Linux), it is also killed at each single call it makes to the disk, one after the other.

  python3 -I command/test/killed.py PHYZOME EMPTY_FOLDER [ROUNDS]
"""
import json, os, random, shutil, subprocess, sys, time, wave

program, room = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
rounds = int(sys.argv[3]) if len(sys.argv) > 3 else 150
os.makedirs(room, exist_ok=True)
if os.listdir(room): sys.exit(f"{room} is not empty")
os.chdir(room)
random.seed(1)
bad, killed = [], 0


def run(*words):
    p = subprocess.run([program, *words, "--json"], capture_output=True, text=True, encoding="utf-8")
    try: return json.loads(p.stdout)
    except ValueError: return {"ok": False, "why": "no answer: " + (p.stdout + p.stderr)[:200]}


def text(): return open("night/song.json", encoding="utf-8").read()


def versions(): return run("versions", "night", "--last", "100000")


def told(what, more): bad.append(f"{what}: {str(more)[:300]}")


with wave.open("take.wav", "wb") as w:
    w.setnchannels(1), w.setsampwidth(2), w.setframerate(48000)
    w.writeframes(b"".join((i * 37 % 9001 - 4500).to_bytes(2, "little", signed=True) for i in range(96000)))
run("new", "night", "--bars", "64")
run("add", "night", "round_bass", "--track", "bass", "--notes", "[[0,0.1,30,40]]")
# From a file: a line for Windows is no longer than 32767 letters.
with open("notes.json", "w") as f: json.dump({"set": "bass.notes", "to": [[i * 0.125, 0.1, 30 + i % 20, 40 + i % 80] for i in range(2000)]}, f)
if not (a := run("change", "night", "--from", "notes.json"))["ok"]: told("the beginning", a)
run("add", "night", "wood_kick", "--track", "kick", "--notes", json.dumps([[i, 0.5, 36, 100] for i in range(256)]))
kinds = {
    "change": lambda i: ["change", "night", json.dumps({"set": "bass.tone", "to": 300 + i})],
    "notes": lambda i: ["change", "night", json.dumps({"set": "kick.notes", "to": [[k, 0.5, 36, 1 + (i + k) % 127] for k in range(256)]})],
    "undo": lambda i: ["undo", "night"],
    "add": lambda i: ["add", "night", "take.wav", "--track", f"take{i}"],
}
where, tempo = {"before": 0, "after": 0}, 60.5


def whole(kind, was, had):
    """What has to be true of the song after a kill."""
    global tempo
    try: json.loads(text())
    except ValueError as e: return told(f"{kind}: song.json is not whole", e)
    now = text()
    where["before" if now == was else "after"] += 1
    a = run("check", "night")
    if not a["ok"]: told(f"{kind}: check", a)
    a = versions()
    if not a["ok"] or len(a["versions"]) < had: told(f"{kind}: versions", [had, a])
    # Saving goes on, and undo brings back exactly what was there.
    # Another tempo each time: a change that changes nothing would be no version, and undo would take back the one before it.
    tempo = tempo + 0.01 if tempo < 200 else 60.5
    a = run("change", "night", json.dumps({"set": "bpm", "to": round(tempo, 2)}))
    if not a["ok"]: told(f"{kind}: the next change", a)
    b = run("undo", "night")
    if not b["ok"] or json.loads(text()) != json.loads(now): told(f"{kind}: undo after it", b)


shutil.copytree("night", "first")
for i in range(rounds):
    kind = list(kinds)[i % len(kinds)]
    # Begun anew now and then, so that the list of versions, and with it the time a command takes, stays as it is.
    if i % 20 == 0: shutil.rmtree("night"); shutil.copytree("first", "night")
    # An undo that was done all the same takes away one step for good: here is one for it.
    if kind == "undo" and not (a := run("change", "night", json.dumps({"set": "bass.tone", "to": 3000 + i})))["ok"]: told("a step for undo", a)
    # How long it takes when nobody disturbs it; what it did is taken back. Most of the kills fall where it writes, at the end.
    began = time.monotonic(); a = run(*kinds[kind](1000 + i)); long = time.monotonic() - began
    if not a["ok"]: told(kind, a)
    run("redo" if kind == "undo" else "undo", "night")
    was, had = text(), len(versions()["versions"])
    p = subprocess.Popen([program, *kinds[kind](2000 + i)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(long * random.uniform(0 if i % 4 == 0 else 0.4, 1.1))
    p.kill()
    # Windows has no number of its own for a kill: it ends with the 1 it was given.
    if p.wait() == (1 if os.name == "nt" else -9): killed += 1
    whole(f"{kind} {i}", was, had)
    if len(bad) > 20: break
print(f"{rounds} rounds, {killed} killed while at work; the song was the one before {where['before']} times and the one after {where['after']} times; {len(bad)} wrong")
# Git for Windows brings another program of that name.
if os.name != "nt" and shutil.which("strace"):
    # strace counts each kind of call by itself, so they are gone through one kind after the other. Some have no such name on every chip: hence the ?.
    # Before a close there is no kill: it changes nothing on the disk.
    CALLS = "openat write pwrite64 fsync fdatasync fchmod ftruncate rename renameat renameat2 link linkat unlink unlinkat mkdir mkdirat flock".split()
    # A short song, so that it goes quickly; the calls to the disk are the same.
    run("change", "night", json.dumps({"set": "bass.notes", "to": [[0, 1, 40, 100]]}))
    shutil.rmtree("first"); shutil.copytree("night", "first")
    kinds["finish"] = lambda i: ["finish", "night", "done.wav"]
    for kind, make in kinds.items():
        where, seen = {"before": 0, "after": 0}, {}
        for call in CALLS:
            n = 0
            while len(bad) < 20:
                n += 1
                shutil.rmtree("night"); shutil.copytree("first", "night")
                if os.path.exists("done.wav"): os.remove("done.wav")
                was, had = text(), len(versions()["versions"])
                p = subprocess.run(["strace", "-f", "-o", "/dev/null", "-e", f"trace=?{call}", "-e", f"inject=?{call}:signal=KILL:when={n}", program, *make(n)], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
                if p.returncode == 0: break
                if p.returncode not in (-9, 137): told(f"{kind}: strace at {call} {n}", [p.returncode, p.stderr]); break
                seen[call] = n
                whole(f"{kind}, killed at {call} {n}", was, had)
                # What is called finished is whole, or it is not there.
                if os.path.exists("done.wav") and os.path.getsize("done.wav") != int.from_bytes(open("done.wav", "rb").read(8)[4:], "little") + 8: told(f"finish, killed at {call} {n}", "half a file has its name")
        print(f"{kind}: killed before each of {sum(seen.values())} calls to the disk ({', '.join(f'{k} {v}' for k, v in seen.items())}); the song was the one before {where['before']} times and the one after {where['after']} times")
        if not seen.get("fsync") or not any(k.startswith("rename") for k in seen): told(kind, "no kill before it waited for the disk, or before the new file took its place")
for x in bad: print("- " + x)
sys.exit(bool(bad) or killed < rounds // 3)
