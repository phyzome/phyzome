#!/usr/bin/env python3
# What can be looked at without the compiler, in a few seconds: every link and heading inside the pages, every JSON file, the syntax of the
# scripts, the tables made from the pages and sounds, the licences of the web SDK, and that nothing private came in.
#   python3 -I .github/check.py [BASE]      with BASE also every file and message of the commits since then, those taken out again too
import hashlib, json, os, re, shutil, subprocess, sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
bad = []
files = [f for f in subprocess.run(["git", "ls-files", "-z"], capture_output=True, text=True, check=True).stdout.split("\0") if f and os.path.isfile(f)]
read = lambda f: open(f, encoding="utf-8").read()


# What is private by its form, whoever it belongs to. Only the kind is said and never the text: the log of a check is public too.
PRIVATE = [(what, re.compile(form)) for what, form in (
    ("a path of somebody's home", rb"/(?:Users|home)/(?!runner/)[a-z][\w.-]*/"),
    ("a path on somebody's disk", rb"/Volumes/\w"),
    ("a private key", rb"-----BEGIN [A-Z ]*PRIVATE KEY"),
    ("a key or token", rb"\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_\w{30,}|sk-[\w-]{30,}|(?:AKIA|ASIA)[A-Z0-9]{16}\b|AIza[\w-]{35}|xox[abprs]-[\w-]{10,}|tskey-[\w-]{10,}|npm_[A-Za-z0-9]{36})"),
    ("the name of a machine in a private network", rb"\b[\w-]+\.(?:[\w-]+\.)?ts\.net\b"),
    ("an address in a private network", rb"(?<![\d.])(?:100\.(?:6[4-9]|[7-9]\d|1[01]\d|12[0-7])|192\.168|10\.\d{1,3}|172\.(?:1[6-9]|2\d|3[01]))\.\d{1,3}\.\d{1,3}(?![\d.])"),
)]


def look(where, what):
    for kind, form in PRIVATE:
        at = form.search(what)
        if at: bad.append(f"{where}: {kind}, line {what.count(bytes([10]), 0, at.start()) + 1}")


def headings(page):
    seen, out, text = {}, set(), re.sub(r"^```.*?^```", "", read(page), flags=re.S | re.M)
    for h in re.findall(r"^#+ +(.*)$", text, re.M):
        h = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", h).strip().lower()
        h = re.sub(r"[^\w\- ]", "", h).replace(" ", "-")
        out.add(h if h not in seen else f"{h}-{seen[h]}")
        seen[h] = seen.get(h, 0) + 1
    return out


for page in files:
    # The text of the language's own licences links to files of its own repository.
    if not page.endswith(".md") or page.startswith("core/command/licences/"): continue
    text = re.sub(r"`[^`\n]*`", "", re.sub(r"^```.*?^```", "", read(page), flags=re.S | re.M))
    for link in re.findall(r"\]\(([^)\s]+)\)", text) + re.findall(r'(?:src|href)="([^"]+)"', text):
        if re.match(r"[a-z]+:", link): continue
        to, _, part = link.partition("#")
        there = os.path.normpath(os.path.join(os.path.dirname(page), to)) if to else page
        if not os.path.exists(there): bad.append(f"{page}: {link} leads nowhere")
        elif part and there.endswith(".md") and part not in headings(there): bad.append(f"{page}: {link}: no such heading")

for f in files:
    if f.endswith(".json"):
        try: json.loads(read(f))
        except ValueError as e: bad.append(f"{f}: {e}")
    if f.endswith(".py"):
        try: compile(read(f), f, "exec")
        except SyntaxError as e: bad.append(f"{f}: {e}")
    if f.endswith(".sh"):
        first = read(f).split("\n")[0]
        shell = "bash" if "bash" in first else "sh" if first == "#!/bin/sh" else "zsh"
        if shutil.which(shell):
            r = subprocess.run([shell, "-n", f], capture_output=True, text=True)
            if r.returncode: bad.append(f"{f}: {r.stderr.strip()}")
    if f.endswith((".mjs", ".js")) and shutil.which("node"):
        r = subprocess.run(["node", "--check", f], capture_output=True, text=True)
        if r.returncode: bad.append(f"{f}: {r.stderr.strip()[:300]}")
    look(f, open(f, "rb").read())

if shutil.which("node"):
    r = subprocess.run(["node", "core/command/tools/make-tables.mjs", "--check"], capture_output=True, text=True)
    if r.returncode: bad.append(r.stderr.strip())
else: print("no node: the scripts for it and the made tables were not looked at")

told = read("sdk/phyzome-licences.txt")
terms = [os.path.basename(f) for f in files if f.startswith("core/command/licences/")]
for f in ["NOTICE", "LICENSE", "TRADEMARKS.md"] + ["core/command/licences/" + n for n in terms]:
    if read(f).strip() not in told: bad.append(f"sdk/phyzome-licences.txt has not {f} as it is now: sdk/scripts/licences.sh")
# What is from others goes with every download. The command's own guide says the language's licence.
for f in ("core/command/lay.sh", "core/command/windows/pack.ps1"):
    for n in terms:
        if n != "language.txt" and n not in read(f): bad.append(f"{f} does not pack core/command/licences/{n}")
for f in ("studio/scripts/make-app.sh", "plugin/scripts/build.sh"):
    if "core/command/licences/*" not in read(f): bad.append(f"{f} does not pack core/command/licences")

ids = [s["id"] for s in json.loads(read("sounds/list.json"))]
rows = re.findall(r"^\| `(\w+)` \|", read("sounds/README.md"), re.M)
lie = [f[7:-5] for f in files if re.fullmatch(r"sounds/\w+\.json", f) and f != "sounds/list.json"]
if not sorted(ids) == sorted(rows) == sorted(lie): bad.append("sounds: the files, list.json and the table in README.md do not name the same sounds")
for page in ("README.md", "core/README.md", "plugin/README.md"):
    for n in re.findall(r"(\d+) ready sounds", read(page)):
        if int(n) != len(ids): bad.append(f"{page}: {n} ready sounds, and there are {len(ids)}")

# `phyzome version` says from which source it was built. This mark is written last, when all else is in its place.
of = sorted(f.encode() for f in files if re.match(r"(core|sounds)/.*\.(blood|json)$", f) and not f.endswith(("_tests.blood", "/number.blood")))
mark = hashlib.sha256(b"".join(hashlib.sha256(open(f, "rb").read()).hexdigest().encode() + b"  " + f + b"\n" for f in of)).hexdigest()[:12]
if f'"source {mark}"' not in read("core/command/src/number.blood"): bad.append(f"core/command/src/number.blood: MADE_FROM has to be \"source {mark}\"")

base = sys.argv[1] if len(sys.argv) > 1 else ""
if base:
    git = lambda *a: subprocess.run(["git", *a], capture_output=True, check=True).stdout
    for commit in git("rev-list", f"{base}..HEAD").decode().split(): look(f"the message of {commit[:9]}", git("log", "-1", "--format=%B", commit))
    for line in git("rev-list", "--objects", f"{base}..HEAD").decode().splitlines():
        thing, _, name = line.partition(" ")
        if name and git("cat-file", "-t", thing).strip() == b"blob": look(f"{name} in a commit of this change ({thing[:9]})", git("cat-file", "blob", thing))

print("\n".join(bad) if bad else f"all good: {len(files)} files")
sys.exit(1 if bad else 0)
