#!/usr/bin/env python3
# What can be looked at without the compiler, in a few seconds: every link and heading inside the pages, every JSON file, the syntax of the
# scripts, the tables made from the pages and sounds, the licences of the web SDK, and that no path of somebody's home came in.
#   python3 -I .github/check.py
import json, os, re, shutil, subprocess, sys

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
bad = []
files = [f for f in subprocess.run(["git", "ls-files", "-z"], capture_output=True, text=True, check=True).stdout.split("\0") if f and os.path.isfile(f)]
read = lambda f: open(f, encoding="utf-8").read()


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
    # A name with a small letter after Users, as a real home has.
    if re.search(rb"/(?:Users|home)/[a-z][\w.-]*/", open(f, "rb").read()): bad.append(f"{f}: a path of somebody's home")

if shutil.which("node"):
    r = subprocess.run(["node", "core/command/tools/make-tables.mjs", "--check"], capture_output=True, text=True)
    if r.returncode: bad.append(r.stderr.strip())
else: print("no node: the scripts for it and the made tables were not looked at")

told = read("sdk/phyzome-licences.txt")
for f in ["NOTICE", "LICENSE", "TRADEMARKS.md"] + ["core/command/licences/" + n for n in ("language.txt", "language-third-party.md", "unicode.txt")]:
    if read(f).strip() not in told: bad.append(f"sdk/phyzome-licences.txt has not {f} as it is now: sdk/scripts/licences.sh")

ids = [s["id"] for s in json.loads(read("sounds/list.json"))]
rows = re.findall(r"^\| `(\w+)` \|", read("sounds/README.md"), re.M)
lie = [f[7:-5] for f in files if re.fullmatch(r"sounds/\w+\.json", f) and f != "sounds/list.json"]
if not sorted(ids) == sorted(rows) == sorted(lie): bad.append("sounds: the files, list.json and the table in README.md do not name the same sounds")
for page in ("README.md", "core/README.md", "plugin/README.md"):
    for n in re.findall(r"(\d+) ready sounds", read(page)):
        if int(n) != len(ids): bad.append(f"{page}: {n} ready sounds, and there are {len(ids)}")

print("\n".join(bad) if bad else f"all good: {len(files)} files")
sys.exit(1 if bad else 0)
