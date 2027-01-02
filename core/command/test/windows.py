#!/usr/bin/env python3
"""What only Windows has: three shells, drives and \\, long paths, names it cannot keep, files that somebody holds, links, and a program that is ended
in the middle of saving.

  python -I command/test/windows.py PHYZOME.exe EMPTY_FOLDER [HOW_OFTEN_KILLED]

Nothing is played.
"""
import ctypes, hashlib, json, os, random, re, subprocess, sys, time

program, room = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
kills = int(sys.argv[3]) if len(sys.argv) > 3 else 1000
here = os.path.dirname(os.path.abspath(__file__))
os.makedirs(room, exist_ok=True)
if os.listdir(room): sys.exit(f"{room} is not empty")
wrong, tempos = {}, 40


def tempo():
    """Another one each time: a change that changes nothing would be no version, and undo would take back the one before it."""
    global tempos
    tempos += 1
    return tempos


def judge(what, good, more=""):
    wrong.setdefault(what, [])
    if not good: wrong[what].append(str(more)[:700])


def run(*words, at=room, seconds=120):
    try: p = subprocess.run([program, *words, "--json"], cwd=at, capture_output=True, timeout=seconds)
    except subprocess.TimeoutExpired: return {"ok": False, "why": f"no answer after {seconds} seconds", "do": ""}
    try: return json.loads(p.stdout.decode("utf-8"))
    except ValueError: return {"ok": False, "why": f"no answer, ended with {p.returncode}: {p.stdout[:200]} {p.stderr[:200]}"}


class Io(ctypes.Structure): _fields_ = [(x, ctypes.c_ulonglong) for x in ("reads", "writes", "others", "read", "written", "more")]


def run_and_read(*words, at=room):
    """The answer, and how many bytes the program read, which Windows counts."""
    p = subprocess.Popen([program, *words, "--json"], cwd=at, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    out, io = p.communicate()[0], Io()
    if not ctypes.WinDLL("kernel32").GetProcessIoCounters(ctypes.c_void_p(int(p._handle)), ctypes.byref(io)): raise ctypes.WinError()
    return json.loads(out.decode("utf-8")), io.read


def text(path): return open(path, encoding="utf-8", newline="").read()


# The first song, line by line as README.md has it, in each shell.
page = text(os.path.join(here, "../../README.md")).replace("\r\n", "\n")
lines = re.search(r"## A first song\n\n```sh\n(.*?)```", page, re.S)[1].splitlines()
same = {x.split("  ")[1]: x.split("  ")[0] for x in text(os.path.join(here, "same_sound.txt")).splitlines() if re.match(r"[0-9a-f]{64}  ", x)}
way = {**os.environ, "PATH": os.path.dirname(program) + ";" + os.environ["PATH"]}
for shell in ("powershell", "pwsh", "cmd"):
    at = os.path.join(room, shell)
    os.mkdir(at)
    for line in lines:
        ask = f'cmd.exe /d /s /c "{line}"' if shell == "cmd" else [shell, "-NoProfile", "-Command", line + "; exit $LASTEXITCODE"]
        if shell != "cmd":
            # As if typed: the line comes from a file, so that no other quoting lies over it.
            open(at + ".ps1", "w", encoding="utf-8-sig").write(line + "\nexit $LASTEXITCODE\n")
            ask = [shell, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", at + ".ps1"]
        p = subprocess.run(ask, cwd=at, env=way, capture_output=True)
        judge(f"the first song in {shell}", p.returncode == 0, (line, p.stdout, p.stderr))
    made = os.path.join(at, "night.wav")
    judge(f"and it sounds as on a Mac, {shell}", os.path.isfile(made) and hashlib.sha256(open(made, "rb").read()).hexdigest() in same.values(), "")
# A word with a space in JSON.
open(room + "/t.ps1", "w", encoding="utf-8-sig").write("""phyzome change night '{"set":"title","to":"My \\"best\\" song, Zoë"}'\nexit $LASTEXITCODE\n""")
p = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", room + "/t.ps1"], cwd=room + "/powershell", env=way, capture_output=True)
judge("a title with spaces, quotes and an accent from PowerShell 5.1", p.returncode == 0 and json.loads(text(room + "/powershell/night/song.json"))["title"] == 'My "best" song, Zoë', p)

# Paths.
deep = "\\".join(["a folder with a long name, number %d" % i for i in range(9)])
for what, at in [("spaces and accents", "Zoë Ünal's Müsik 音楽"), ("more than 260 letters", deep)]:
    whole = os.path.join(room, at)
    os.makedirs("\\\\?\\" + whole)
    for form, name in [("whole", whole + "\\night one"), ("with a \\ behind it", whole + "\\night one\\"), ("with /", whole.replace("\\", "/") + "/night one"), ("the long form", "\\\\?\\" + whole + "\\night one"),
                       ("over the network", "\\\\localhost\\" + whole[0] + "$" + whole[2:] + "\\night one"), ("its song.json", whole + "\\night one\\song.json")]:
        if form == "whole":
            a = run("new", name); judge(f"{what}: new", a["ok"], a)
            b = run("add", name, "round_bass", "--notes", "[[0,1,40,100]]"); judge(f"{what}: add", b["ok"], b)
        a = run("change", name, '{"set":"bpm","to":%d}' % tempo()); judge(f"{what}, {form}: change", a["ok"], a)
        a = run("undo", name); judge(f"{what}, {form}: undo", a["ok"], a)
        a = run("render", name, whole + f"\\out {len(form)}.wav"); judge(f"{what}, {form}: render", a["ok"] and os.path.isfile("\\\\?\\" + a["file"].replace("/", "\\")), a)
    a = run("save-sound", whole + "\\night one", "round_bass", whole + "\\my bass.json"); judge(f"{what}: save-sound", a["ok"], a)
    a = run("add", whole + "\\night one", whole + "\\my bass.json", "--track", "two"); judge(f"{what}: add a saved sound", a["ok"], a)
    a = run("add", whole + "\\night one", whole + "\\out 5.wav", "--track", "sung"); judge(f"{what}: add a recording", a["ok"], a)
    a = run("finish", whole + "\\night one", whole + "\\it.wav"); judge(f"{what}: finish", a["ok"], a)
    left = [x for x in os.listdir("\\\\?\\" + whole) + os.listdir("\\\\?\\" + whole + "\\night one") if "tmp" in x or x.startswith(".")]
    judge(f"{what}: nothing is left beside", left == [], left)
inner = os.path.join(room, "inner"); os.mkdir(inner)
for name in ("..\\up", ".\\here", "sub\\night"):
    a = run("new", name, at=inner); judge(f"new {name}", a["ok"] and os.path.isfile(os.path.join(inner, name, "song.json")), a)
    a = run("show", name, at=inner); judge(f"show {name}", a["ok"], a)
a = run("show", ".", at=inner + "\\here"); judge("show . in the song's folder", a["ok"], a)
# C:\\night, the top of a drive, when it may be written.
top = os.path.splitdrive(room)[0] + "\\phyzome-try-%d" % os.getpid()
a = run("new", top); judge("a song at the top of a drive", a["ok"], a)
if a["ok"]:
    a = run("change", top, '{"set":"bpm","to":99}'); judge("a song at the top of a drive: change", a["ok"], a)
    a = run("add", top, "round_bass", "--notes", "[[0,1,40,100]]"); a = run("render", top, top + ".wav"); judge("a file at the top of a drive", a["ok"] and os.path.isfile(top + ".wav"), a)
    subprocess.run(["cmd", "/c", "rmdir", "/s", "/q", top]); os.path.exists(top + ".wav") and os.remove(top + ".wav")

# Names Windows cannot keep are refused, and nothing is made.
before = sorted(os.listdir(inner))
for name in ("aux", "NUL", "com1", "a:b", "C:night", "night.", "night ", "what?", 'say "x"', "a|b", "sub\\con\\x"):
    a = run("new", name, at=inner); judge("names that cannot be kept", not a["ok"] and "Windows cannot keep" in a["why"], (name, a))
for name in ("nul.wav", "x:y.wav"):
    a = run("render", "sub\\night", name, at=inner); judge("files that cannot be kept", not a["ok"] and "Windows cannot keep" in a["why"], (name, a))
judge("nothing was made of them", sorted(os.listdir(inner)) == before, os.listdir(inner))
run("new", "kit", at=inner); run("add", "kit", "round_bass", "--notes", "[[0,1,40,100]]", at=inner); run("render", "kit", "r.wav", at=inner)
os.replace(inner + "/r.wav", inner + "/Aux.in.wav")
open(inner + "/list.json", "w").write("[]")

# A path that leads nowhere. Windows has other numbers for that than a Mac: each is refused soon and in words, and nothing is made.
open(inner + "/r.wav", "w").close()
shut = inner + "\\shut"; os.mkdir(shut); subprocess.run(["icacls", shut, "/deny", "*S-1-1-0:(OI)(CI)(F)"], check=True, capture_output=True)
none = next(x for x in "QRSTUVWXY" if not os.path.exists(x + ":\\"))
there = sorted(os.listdir(inner))
for what, path, said in [("a file in the place of a folder", "r.wav\\x", "no folder"), ("a name that is too long", "a" * 300, "255 letters"), ("a folder that may not be looked into", "shut\\x", "may not be"),
                         ("a drive that is not there", none + ":\\x", "not there"), ("a share that is not there", "\\\\localhost\\no such share\\x", ""), ("a computer that is not there", "\\\\no-such-computer.invalid\\a\\x", "")]:
    for words in (["new", path], ["save-sound", "kit", "round_bass", path + ".json"], ["render", "kit", path + ".wav"], ["show", path]):
        began = time.monotonic(); a = run(*words, at=inner, seconds=60); took = time.monotonic() - began
        print(f"      {words[0]}, {what}, {took:.1f} s: {a.get('why')} | {a.get('limit')} | {a.get('do')}")
        # For a computer that nobody finds Windows has several numbers, and not the same one each time. Those the compiler's library does not know become
        # one for "something went wrong", which a broken disk has too: then the general words are all that can be said truly.
        general = "could not be read or written" in a["why"] and what != "a computer that is not there"
        judge(f"{what}: refused, with a reason and what helps", not a["ok"] and a["why"] and a["do"] and not general, (words[0], a))
        judge(f"{what}: the reason", said in a["why"] + a.get("limit", "") or words[0] in ("render", "show"), (words[0], a))
        judge(f"{what}: soon", took < 45, (words[0], took))
subprocess.run(["icacls", shut, "/remove:d", "*S-1-1-0"], check=True, capture_output=True)
judge("nothing was made of these paths", sorted(os.listdir(inner)) == there and os.listdir(shut) == [], (os.listdir(inner), os.listdir(shut)))
a = run("new", "kit", at=inner); judge("a name that is taken, and the next one is offered", not a["ok"] and "kit-2" in a["do"], a)
a = run("save-sound", "kit", "round_bass", "b.json", at=inner); b = run("save-sound", "kit", "round_bass", "b.json", at=inner); judge("and for a saved sound", a["ok"] and not b["ok"] and "b-2.json" in b["do"], (a, b))
# A recording that is missing, beside large files of another length.
run("new", "lacks", at=inner); run("add", "lacks", "kit.wav" if os.path.exists(inner + "/kit.wav") else "Aux.in.wav", "--track", "sung", at=inner)
held = inner + "/lacks/song audio/"; mine = os.listdir(held)
judge("a recording is in", len(mine) == 1, mine)
if mine:
    os.replace(held + mine[0], inner + "/away.wav")
    for i in range(4):
        with open(held + f"z{i}.wav", "wb") as f: f.write(b"RIFF\0\0\0\0WAVE"); f.truncate(1 << 30)
    # What was read decides. How long it took depends on the machine too; that is only a guard against standing still.
    def unread():
        began = time.monotonic(); a, much = run_and_read("check", "lacks", at=inner); took = time.monotonic() - began
        print(f"      check beside four large files: {took:.1f} s, and {much:,} bytes were read")
        return took < 60 and much < 10_000_000, "is missing" in json.dumps(a), (took, much, a)
    few, said, all_of_it = unread()
    judge("a recording that is missing makes nobody read four large files", few and said, all_of_it)
    # The same question beside four that do have to be read, since each begins as the missing one does: if this is not seen, the line above proves nothing.
    with open(inner + "/away.wav", "rb") as f: whole = f.read()
    for i in range(4):
        with open(held + f"z{i}.wav", "wb") as f: f.write(whole); f.truncate(1 << 26)
    few, said, all_of_it = unread()
    judge("and it is seen when they are read", not few and said and all_of_it[1] >= 4 << 26 and all_of_it[0] < 60, all_of_it)
    os.replace(inner + "/away.wav", held + "other.wav"); a = run("check", "lacks", at=inner)
    judge("and is found under another name", a["ok"] and "other.wav is the same file" in json.dumps(a), a)
    for i in range(4): os.remove(held + f"z{i}.wav")

# Files as editors and PowerShell write them.
change = '[{"set":"title","to":"Zoë"}]'
for how, b in [("UTF-8 with a mark", b"\xef\xbb\xbf" + change.encode()), ("two bytes a letter", b"\xff\xfe" + change.encode("utf-16-le")), ("lines that end as on Windows", change.replace(",", ",\r\n").encode())]:
    open(inner + "/c.json", "wb").write(b)
    a = run("change", "kit", "--from", "c.json", at=inner); judge(f"--from, {how}", a["ok"] and json.loads(text(inner + "/kit/song.json"))["title"] == "Zoë", a)
song = inner + "/kit/song.json"
as_edited = text(song).replace("\n", "\r\n") + "\r\n"
open(song, "w", encoding="utf-8", newline="").write(as_edited)
a = run("change", "kit", '{"set":"bpm","to":77}', at=inner); b = run("undo", "kit", at=inner)
judge("a song whose lines end as on Windows comes back to the byte", a["ok"] and b["ok"] and text(song) == as_edited, (a, b))
# What is said comes as UTF-8.
p = subprocess.run([program, "show", "kit"], cwd=inner, capture_output=True); judge("what is said is UTF-8", "Zoë" in p.stdout.decode("utf-8", "replace") and b"\r\n" not in p.stdout, p.stdout[:200])

# The line is read again when a shell took the " out of a change. Every other word in it is then what it was: \, " and { in a wish, as programs write them.
for odd in ["a b\\", 'say "x"', '\\"', '{"a":1}', "{a", "[loud] bass", 'C:\\a b\\', "it's", "'{x}'", '"', "Zoë 🌸", 'x\\\\"y z\\\\', "^%PATH%&|"]:
    p = subprocess.run(f'"{program}" change kit "{{"set":"bpm","to":{tempo()}}}" {subprocess.list2cmdline(["--wish", odd])} --json', cwd=inner, capture_output=True)
    a = run("versions", "kit", at=inner)
    judge("a wish beside a change whose marks are gone stays as typed", p.returncode == 0 and a["versions"][-1]["what"] == "wish: " + odd, (odd, p.stdout[:200], str(a)[-300:]))

# Somebody holds the song.
k = ctypes.WinDLL("kernel32", use_last_error=True); k.CreateFileW.restype = ctypes.c_void_p
def hold(path, share): return ctypes.c_void_p(k.CreateFileW(path, 0x80000000, share, None, 3, 0, None))
was = text(song); h = hold(os.path.abspath(song), 1)
a = run("change", "kit", '{"set":"bpm","to":88}', at=inner); k.CloseHandle(h)
judge("a song that somebody keeps from being written stays as it was", not a["ok"] and text(song) == was and a["do"], a)
a = run("change", "kit", '{"set":"bpm","to":88}', at=inner); judge("and is changed when it is free", a["ok"], a)
h = hold(os.path.abspath(song), 7); a = run("change", "kit", '{"set":"bpm","to":89}', at=inner); k.CloseHandle(h); judge("a song that somebody only reads is changed", a["ok"], a)
subprocess.run(["attrib", "+r", os.path.abspath(song)]); was = text(song)
a = run("change", "kit", '{"set":"bpm","to":90}', at=inner); judge("a song that is write-protected stays as it was", not a["ok"] and text(song) == was, a)
subprocess.run(["attrib", "-r", os.path.abspath(song)])

# Links out of the folder.
for what, make in [("a junction in place of the versions", lambda at: subprocess.run(["cmd", "/c", "mklink", "/J", at + "\\song versions", inner + "\\kit"], capture_output=True)),
                   ("a link in place of song.json", lambda at: (os.remove(at + "\\song.json"), os.symlink(inner + "\\kit\\song.json", at + "\\song.json")))]:
    at = os.path.join(room, "got %d" % len(what)); os.mkdir(at); open(at + "/song.json", "w").write(text(song)); make(at)
    was, n = text(song), sorted(os.listdir(inner + "/kit"))
    a = run("change", at, '{"set":"bpm","to":91}'); judge(what + " is not followed", not a["ok"] and text(song) == was and sorted(os.listdir(inner + "/kit")) == n, a)
subprocess.run(["cmd", "/c", "mklink", "/J", room + "\\way", inner + "\\kit"], capture_output=True)
a = run("change", room + "\\way", '{"set":"bpm","to":92}'); judge("a song reached through a junction is changed", a["ok"] and json.loads(text(song))["bpm"] == 92, a)
drive = next((x for x in "QRSTUV" if not os.path.exists(x + ":\\")), None)
subprocess.run(["subst", drive + ":", inner]); a = run("change", drive + ":\\kit", '{"set":"bpm","to":93}'); judge("a song on a drive made with subst", a["ok"], a); subprocess.run(["subst", drive + ":", "/d"])

# Ended in the middle, again and again, at any moment: the song is whole, old or new, and every change that was answered is there.
at = os.path.join(room, "killed"); run("new", at, "--bars", "1000"); run("add", at, "round_bass", "--track", "bass", "--notes", "[[0,0.25,40,100]]")
began = time.perf_counter(); run("change", at, '{"set":"bpm","to":101}'); whole_time = time.perf_counter() - began
answered, ended = set(), 0
for i in range(1, kills + 1):
    p = subprocess.Popen([program, "change", at, json.dumps({"add": "bass", "note": [i, 0.25, 41, 90]}), "--json"], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    time.sleep(random.random() * whole_time * 1.2)
    p.kill(); out = p.communicate()[0]
    if b'"ok":true' in out: answered.add(i)
    else: ended += 1
    try: now = json.loads(text(at + "/song.json"))
    except ValueError as e: judge("a song ended in the middle of saving is whole", False, (i, e)); break
    notes = {x[0] for x in now["lines"][now["parts"]["bass"]["line"]]}
    judge("a song ended in the middle of saving is whole", True)
    judge("what was answered is there", answered <= notes, (i, sorted(answered - notes)))
    if i % 50 == 0:
        v = run("versions", at, "--last", "500"); judge("the versions are whole", v["ok"] and run("check", at)["ok"], v)
was = text(at + "/song.json")
a, b = run("undo", at), run("redo", at); judge("undo and redo after that", a["ok"] and b["ok"] and text(at + "/song.json") == was, (a, b))
left = [x for x in os.listdir(at) if "tmp" in x]; judge("nothing is left of it", left == [], left)
log = text(at + "/song versions/versions.jsonl").splitlines()
print(f"killed {kills} times, {ended} of them before the answer; {len(log)} versions, {whole_time * 1000:.0f} ms a change")
judge("it was ended in the middle often enough", ended > kills // 4, ended)
wavs = os.path.join(room, "wavs"); os.mkdir(wavs)
for i in range(12):
    p = subprocess.Popen([program, "finish", inner + "\\kit", wavs + "\\f.wav"], stdout=subprocess.PIPE, stderr=subprocess.PIPE); time.sleep(random.random() * 0.4); p.kill(); p.communicate()
    try: json.loads(text(song)); good = True
    except ValueError: good = False
    judge("finish ended in the middle leaves a whole song", good and run("check", "kit", at=inner)["ok"])
a = run("finish", inner + "\\kit", wavs + "\\f.wav"); judge("and the next finish tidies up", a["ok"] and os.listdir(wavs) == ["f.wav"], (a, os.listdir(wavs)))

for what, list_ in wrong.items(): print(f"{'WRONG' if list_ else 'good '} {what}" + (f": {len(list_)} times, first {list_[0]}" if list_ else ""))
sys.exit(1 if any(wrong.values()) else 0)
