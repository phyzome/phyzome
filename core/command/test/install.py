#!/usr/bin/env python3
"""Fetching, installing, bringing up to date and removing, with what command/pack.sh made. Everything happens in EMPTY_FOLDER; no setting of
the Mac is touched, and nothing is fetched from anywhere but this disk.

  python3 -I command/test/install.py PACKED_FOLDER EMPTY_FOLDER
"""
import glob, hashlib, os, shutil, subprocess, sys

laid, room = (os.path.realpath(p) for p in sys.argv[1:3])
packed = [p for p in glob.glob(laid + "/phyzome-*-macos-arm64") if os.path.isdir(p)][0]
os.makedirs(room, exist_ok=True)
if os.listdir(room): sys.exit(f"{room} is not empty")
wrong, tried = [], 0


def need(ok, words, more=""):
    global tried
    tried += 1
    if not ok: wrong.append(words); print("WRONG", words, more, flush=True)


def sh(*words, cwd=room, stdin=None, **env):
    p = subprocess.run(["/bin/sh", *words], cwd=cwd, input=stdin, capture_output=True, text=True, env={"PATH": "/usr/bin:/bin", "HOME": room + "/home", **env})
    return p.returncode, p.stdout + p.stderr


def files(at):
    return {os.path.relpath(os.path.join(d, f), at): hashlib.sha256(open(os.path.join(d, f), "rb").read()).hexdigest() for d, _, all_ in os.walk(at) for f in all_ if os.path.exists(os.path.join(d, f))}


os.makedirs(room + "/home")
script = packed + "/install.sh"
# A space and a sign in the name, as people have them.
to = room + "/my tools & more"
code, said = sh(script, to)
need(code == 0 and said.startswith("ok:"), "install", said)
here = files(to)
need(set(here) == {"bin/phyzome", "share/phyzome/LICENCES.txt", "share/phyzome/SKILL.md", "share/phyzome/remove.sh", "share/phyzome/files.txt"}, "just these files", str(set(here)))
need(here["bin/phyzome"] == files(packed)["phyzome"], "the same program")
p = subprocess.run([to + "/bin/phyzome", "new", "night"], cwd=room, capture_output=True, text=True)
need(p.returncode == 0 and os.path.exists(room + "/night/song.json"), "it runs from there", p.stdout + p.stderr)
song = files(room + "/night")
need(not os.listdir(room + "/home"), "nothing is in the home folder")
text = open(to + "/share/phyzome/LICENCES.txt").read()
need(all(w in text for w in ("CC0 1.0", "MIT License", "Apache License", "UNICODE LICENSE")), "the licence texts are whole")
if os.path.exists(packed + "/LICENSE"):
    need(all(open(f"{packed}/{t}").read() in text for t in ("LICENSE", "NOTICE", "TRADEMARKS.md")), "with ours, the notice and what is said of the name")

# Once more is an update; and with another program too.
need(sh(script, to)[1].startswith("ok: phyzome in"), "again")
need(files(to) == here, "the same files after it")
other = room + "/newer"
shutil.copytree(packed, other)
with open(other + "/LICENCES.txt", "a") as f: f.write("\nnewer\n")
need(sh(other + "/install.sh", to)[0] == 0 and files(to)["share/phyzome/LICENCES.txt"] != here["share/phyzome/LICENCES.txt"], "an update brings the new files")
need(open(to + "/share/phyzome/files.txt").read().count("\n") == 4, "and the list names only them")

# Something of somebody else is left alone, both ways.
foreign = room + "/foreign"
os.makedirs(foreign + "/bin")
open(foreign + "/bin/phyzome", "w").write("mine")
code, said = sh(script, foreign)
need(code == 1 and files(foreign) == {"bin/phyzome": hashlib.sha256(b"mine").hexdigest()}, "a foreign phyzome is not written over", said)
need(sh(script, "--remove", foreign)[0] == 1 and os.path.exists(foreign + "/bin/phyzome"), "nor removed")
os.symlink(foreign + "/bin/phyzome", room + "/link")
os.makedirs(room + "/linked/bin")
os.symlink(foreign + "/bin/phyzome", room + "/linked/bin/phyzome")
need(sh(script, room + "/linked")[0] == 1 and open(foreign + "/bin/phyzome").read() == "mine", "a link is not written through")
broken = room + "/broken"
shutil.copytree(packed, broken)
open(broken + "/phyzome", "w").write("#!/bin/sh\nexit 3\n")
need(sh(broken + "/install.sh", room + "/no")[0] == 1 and not os.path.exists(room + "/no"), "a program that does not run is not installed")
need(sh(script)[0] == 1 and sh(script, "a", "b")[0] == 1 and sh(script, "--help")[0] == 1, "it wants one folder")

# Links, and a list that is not ours: nothing is written, neither here nor where the link leads.
def refused(at, words, *also):
    before = {p: (os.readlink(p) if os.path.islink(p) else None) for d, a, b in os.walk(at) for p in [os.path.join(d, x) for x in a + b]}, files(at), [files(x) for x in also]
    for how in ([], ["--remove"]):
        code, said = sh(script, *how, at)
        after = {p: (os.readlink(p) if os.path.islink(p) else None) for d, a, b in os.walk(at) for p in [os.path.join(d, x) for x in a + b]}, files(at), [files(x) for x in also]
        need(code == 1 and said.startswith("no: ") and before == after, f"{words} {how}: refused, nothing written", said)


for n, what in enumerate(("bin", "share", "share/phyzome")):
    at, away = f"{room}/linked {n}", f"{room}/away {n}"
    os.makedirs(os.path.dirname(f"{at}/{what}"))
    os.makedirs(away)
    os.symlink(away, f"{at}/{what}")
    refused(at, what + " is a link", away)
elsewhere = room + "/elsewhere"
os.makedirs(elsewhere)
open(elsewhere + "/list", "w").write("mine\n")
for n, what in enumerate(("link", "dangling", "foreign", "empty", "folder")):
    at = f"{room}/list {n}"
    os.makedirs(at + "/share/phyzome")
    there = at + "/share/phyzome/files.txt"
    if what == "link": os.symlink(elsewhere + "/list", there)
    elif what == "dangling": os.symlink(elsewhere + "/nothing", there)
    elif what == "folder": os.makedirs(there)
    else: open(there, "w").write("mine\n" if what == "foreign" else "")
    refused(at, "files.txt: " + what, elsewhere)
open(room + "/list 2/bin", "w").write("a file")
refused(room + "/list 2", "bin is a file")

# The phyzome from before, 0.x. A small program stands in for it: the same words inside, and the same answer.
ANSWER = '{"command":"version","ok":true,"version":"0.7.1"}'


def built(name, words, first=""):
    source = f"{room}/{name}.c"
    open(source, "w").write('#include <stdio.h>\nconst char *volatile words = "%s";\nint main(void) { %s puts(%s); return 0; }\n' % (words, first, '"' + ANSWER.replace('"', '\\"') + '"'))
    p = subprocess.run(["/usr/bin/cc", "-o", f"{room}/{name}", source], capture_output=True, text=True)
    if p.returncode: sys.exit("the program that stands in for the old phyzome could not be built: " + p.stderr)
    return open(f"{room}/{name}", "rb").read()


OLD = built("stand-in", "PHYZOME is a headless music instrument")


def with_old(name, text=OLD):
    at = f"{room}/{name}"
    os.makedirs(at + "/bin")
    open(at + "/bin/phyzome", "wb").write(text if isinstance(text, bytes) else text.encode())
    os.chmod(at + "/bin/phyzome", 0o755)
    return at


at = with_old("had the old one")
code, said = sh(script, at)
need(code == 1 and "0.7.1" in said and "--replace-old" in said and files(at) == {"bin/phyzome": hashlib.sha256(OLD).hexdigest()}, "the old one is named and left", said)
code, said = sh(script, "--replace-old", at)
there = files(at)
need(code == 0 and there["bin/phyzome-0.7.1"] == hashlib.sha256(OLD).hexdigest() and there["bin/phyzome"] == files(packed)["phyzome"] and "skill targets" in said, "both are there", said)
need(sh(script, at)[0] == 0 and files(at) == there, "an update after it needs no word, and keeps it")
code, said = sh(at + "/share/phyzome/remove.sh")
need(code == 0 and list(files(at)) == ["bin/phyzome-0.7.1"] and at + "/bin/phyzome-0.7.1" in said, "removing leaves the old one and says where", said)
at = with_old("its place is taken")
open(at + "/bin/phyzome-0.7.1", "w").write("something else")
before = files(at)
need(sh(script, "--replace-old", at)[0] == 1 and files(at) == before, "never over a name that is taken")
at = with_old("done half way")
os.link(at + "/bin/phyzome", at + "/bin/phyzome-0.7.1")
need(sh(script, "--replace-old", at)[0] == 0 and files(at) == there, "broken off after the second name: it goes on")
ran = room + "/it ran"
touch = 'fclose(fopen("%s", "w"));' % ran
for name, text in (("somebody else's", built("unknown", "something else", touch)), ("a script that speaks of it", f"#!/bin/sh\n# PHYZOME is a headless music instrument\ntouch '{ran}'\necho '{ANSWER}'\n")):
    at = with_old(name, text)
    before = files(at)
    need(sh(script, "--replace-old", at)[0] == 1 and files(at) == before and not os.path.exists(ran), name + ": not started and not moved")
need(sh(script, "--replace-old", room + "/had none")[0] == 0, "the word does no harm where there is no old one")
# Another one is found first by its name.
front = with_old("in front")
code, said = sh(script, room + "/behind", PATH=f"{front}/bin:{room}/behind/bin:/usr/bin:/bin")
need(code == 0 and "CAREFUL" in said and front + "/bin/phyzome" in said and "0.7.1" in said, "another phyzome in front is told", said)
code, said = sh(script, room + "/behind", PATH=f"{room}/behind/bin:{front}/bin:/usr/bin:/bin")
need(code == 0 and "CAREFUL" not in said and "PATH" not in said, "and one behind is not", said)
bare = subprocess.run(["/bin/sh", script, room + "/shut too"], cwd=room, capture_output=True, text=True, env={"PATH": "/usr/bin:/bin"})
need(bare.returncode == 0, "without a HOME at all", bare.stderr)

# Removing.
open(to + "/bin/mine", "w").write("keep")
code, said = sh(to + "/share/phyzome/remove.sh")
need(code == 0 and files(to) == {"bin/mine": hashlib.sha256(b"keep").hexdigest()} and not os.path.exists(to + "/share"), "only our files go", said)
need(files(room + "/night") == song, "the song is as it was")
need(sh(script, "rel ative")[0] == 0, "a folder from here")
with open(room + "/rel ative/share/phyzome/LICENCES.txt", "a") as f: f.write("x")
code, said = sh(script, "--remove", "rel ative")
need(set(files(room + "/rel ative")) == {"share/phyzome/LICENCES.txt", "share/phyzome/files.txt"} and "left alone" in said, "what was changed is left and told", said)

# A Mac that knows nothing: no home folder, no PATH to speak of.
code, said = sh(script, room + "/bare", HOME="", PATH="")
need(code == 0, "with a blank home and no PATH", said)
p = subprocess.run([room + "/bare/bin/phyzome", "new", "bare song"], cwd=room, capture_output=True, text=True, env={})
need(p.returncode == 0, "it runs with nothing in its environment", p.stdout + p.stderr)
need(sh(room + "/bare/share/phyzome/remove.sh", HOME="", PATH="")[0] == 0 and not os.path.exists(room + "/bare/bin"), "and goes again so")

# A folder that may not be written: said in words, and nothing is left there.
os.makedirs(room + "/shut")
os.chmod(room + "/shut", 0o555)
bare = subprocess.run(["/bin/sh", script, room + "/shut"], cwd=room, capture_output=True, text=True, env={"PATH": "/usr/bin:/bin"})
need(bare.returncode == 1 and bare.stderr.startswith("no: ") and "may not be written" in bare.stderr, "a shut folder, and no HOME", bare.stderr)
code, said = sh(script, room + "/shut")
need(code == 1 and said.startswith("no: ") and "may not be written" in said and said.count("\n") == 1 and not os.listdir(room + "/shut"), "a folder that is shut", said)
os.chmod(room + "/shut", 0o755)

# Broken off at each step, as by a power cut: there is a whole phyzome at every moment, the next run mends it, and nothing stays behind.
newer = room + "/other version"
shutil.copytree(packed, newer)
with open(newer + "/phyzome", "ab") as f: f.write(b"\0")
with open(newer + "/SKILL.md", "a") as f: f.write("newer\n")
tools = room + "/tools"
os.makedirs(tools)
for tool in ("cp", "mv", "mkdir", "chmod", "cat", "rm"):
    real = [p for p in ("/bin/" + tool, "/usr/bin/" + tool) if os.path.exists(p)][0]
    open(f"{tools}/{tool}", "w").write(f'#!/bin/sh\nn=$(( $(/bin/cat "$COUNT") + 1 )); echo $n > "$COUNT"\n[ $n -eq "$STOP" ] && {{ kill -9 $PPID; exit 1; }}\nexec {real} "$@"\n')
    os.chmod(f"{tools}/{tool}", 0o755)
steps = 0
for stop in range(1, 40):
    at = f"{room}/broken off/{stop}"
    os.makedirs(at)
    need(sh(script, at)[0] == 0, "the version before")
    open(room + "/count", "w").write("0")
    code, said = sh(newer + "/install.sh", at, PATH=f"{tools}:/usr/bin:/bin", COUNT=room + "/count", STOP=str(stop))
    if code == 0: break
    steps += 1
    now = files(at)["bin/phyzome"]
    need(now in (files(packed)["phyzome"], files(newer)["phyzome"]), f"a whole phyzome when stopped at step {stop}")
    need(subprocess.run([at + "/bin/phyzome", "--version"], capture_output=True).returncode == 0, f"it runs when stopped at step {stop}")
    code, said = sh(newer + "/install.sh", at)
    need(code == 0 and files(at)["bin/phyzome"] == files(newer)["phyzome"] and files(at)["share/phyzome/SKILL.md"] == files(newer)["SKILL.md"] and len(files(at)) == 5, f"the next run mends it, step {stop}", said + str(files(at)))
    need(sh(at + "/share/phyzome/remove.sh")[0] == 0 and not os.listdir(at), f"and it goes whole, step {stop}")
need(steps >= 8, f"broken off at {steps} steps")

# The mark of a browser: refused in words, before macOS stops it with a window.
marked = room + "/marked"
shutil.copytree(packed, marked)
subprocess.run(["/usr/bin/xattr", "-w", "com.apple.quarantine", "0081;00000000;Test;", marked + "/phyzome"], check=True)
code, said = sh(marked + "/install.sh", room + "/from a browser")
need(code == 1 and "downloaded by a browser" in said and not os.path.exists(room + "/from a browser"), "with the mark of a browser", said)

# Fetched by the install line, from a folder on this disk in place of an address.
sums = subprocess.run(["/usr/bin/shasum", "-a", "256", "-c", "SHA256SUMS"], cwd=laid, capture_output=True, text=True)
need(sums.returncode == 0 and sums.stdout.count(": OK") == 2, "the sums are right", sums.stdout + sums.stderr)
web = room + "/web"
os.makedirs(web)
archive = glob.glob(laid + "/*.tar.gz")[0]
shutil.copy(archive, web)
text = open(laid + "/get.sh").read()
address = [x for x in text.split("\n") if x.startswith("    from=")][0].split()[0][5:]
get = text.replace(address, "file://" + web.replace(" ", "%20"))
code, said = sh("-s", stdin=get)
need(code == 0 and files(room + "/home/.local")["bin/phyzome"] == files(packed)["phyzome"], "the install line, into ~/.local", said)
code, said = sh("-s", "--", room + "/fetched here", stdin=get, TMPDIR=room)
need(code == 0 and os.path.exists(room + "/fetched here/bin/phyzome") and not glob.glob(room + "/phyzome.*"), "the install line, into a folder, and nothing of the download stays", said)
need(sh("-s", stdin=get, HOME="")[0] == 1, "the install line without a home says so")
for cut in (len(get) // 3, len(get) - 12):
    before = files(room + "/home/.local")
    sh("-s", stdin=get[:cut])
    need(files(room + "/home/.local") == before, "a script that arrives in part does nothing")
data = open(archive, "rb").read()
for name, bad in (("in part", data[:-1000]), ("changed", data[:5000] + bytes([data[5000] ^ 1]) + data[5001:])):
    open(web + "/" + os.path.basename(archive), "wb").write(bad)
    code, said = sh("-s", "--", room + "/never", stdin=get)
    need(code == 1 and "not what was published" in said and not os.path.exists(room + "/never"), f"an archive that arrives {name}", said)
os.remove(web + "/" + os.path.basename(archive))
code, said = sh("-s", "--", room + "/never", stdin=get)
need(code == 1 and "could not be fetched" in said and not os.path.exists(room + "/never"), "an archive that is not there", said)
print(f"{tried} things tried, {len(wrong)} wrong")
sys.exit(bool(wrong))
