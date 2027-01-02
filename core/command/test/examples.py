#!/usr/bin/env python3
"""Runs every example the program shows, with the program itself: in help, in every page of the guide, and in every way that help finds.

  python3 -I command/test/examples.py PHYZOME EMPTY_FOLDER          on Windows: python -I -X utf8 ...

Nothing is played. Each example of a page follows the ones before it, in one folder, as somebody who works through the page would do it.
"""
import json, math, os, re, shlex, shutil, struct, subprocess, sys, wave

program, room = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
os.makedirs(room, exist_ok=True)
if os.listdir(room):
    sys.exit(f"{room} is not empty")
bad, ran = [], 0


def run(folder, words, must=True):
    global ran
    ran += 1
    done = subprocess.run([program, *words, "--json"], cwd=folder, capture_output=True, text=True)
    lines = done.stdout.splitlines()
    try:
        said = json.loads(lines[0])
        whole = len(lines) == 1 and said["ok"] == (done.returncode == 0)
    except (IndexError, ValueError, KeyError):
        said, whole = {"why": "no answer in its form: " + done.stdout[:200] + done.stderr[:200]}, False
    if not whole or (must and not said["ok"]):
        bad.append(f"{' '.join(words)[:200]}\n    {said.get('at', '')} {said.get('why', '')} | {said.get('limit', '')}")
    if not must and whole and not said["ok"] and not (said["why"] and said["do"]):
        bad.append(f"{words}: the refusal does not say what to do")
    return said


def new_folder(name):
    path = os.path.join(room, name)
    os.makedirs(path)
    # A made-up tone stands for the recording the pages speak of.
    with wave.open(os.path.join(path, "voice.wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(48000)
        w.writeframes(b"".join(struct.pack("<h", int(8000 * math.sin(i * 0.05))) for i in range(192000)))
    return path


def commands_in(text):
    for block in re.findall(r"```sh\n(.*?)```", text, re.S):
        for line in block.splitlines():
            if line.startswith("python3 listen.py "):
                yield shlex.split(line)
            elif line.strip():
                words = shlex.split(line)
                if words[0] != "phyzome":
                    bad.append(f"no command of ours: {line}")
                else:
                    yield words[1:]


def song(folder):
    """The song of the page: what the examples of help and of the other pages are about. Made once, then copied."""
    made = os.path.join(room, "page_song", "night")
    if os.path.isdir(made):
        shutil.copytree(made, os.path.join(folder, "night"))
        return
    for words in commands_in(run(folder, ["guide", "song"])["page"]):
        run(folder, words)


def like_the_recording(told):
    """The page finds the two notes of its chord and their vibrato, and what it builds is near the tone it measured."""
    level = lambda t: [float(x) for x in re.findall(r"^overtone [123]: (-?[\d.]+) dB", t, re.M)]
    if len(told) != 5:
        return bad.append(f"imitate: {len(told)} measurements instead of 5")
    heard, low, high, mine, mine_high = told
    for key in ("60.00", "63.94"):
        if f"key {key}," not in heard or f"key {key}," not in mine:
            bad.append(f"imitate: key {key} is not found")
    if "5 times a second" not in low or "5 times a second" not in high:
        bad.append("imitate: the vibrato is not found")
    noise = [[float(x) for x in re.findall(r"^noise .*: (-?[\d.]+) dB", t, re.M)] for t in (heard, mine)]
    if len(level(high)) != 3 or max(abs(a - b) for a, b in zip(level(high), level(mine_high))) > 1.5 or len(noise[0]) != 6 or max(abs(a - b) for a, b in zip(*noise)) > 3:
        bad.append("imitate: what the page builds is not near what it measured")


# The pages, each from the first line to the last.
pages = [p["page"] for p in run(room, ["guide"])["pages"] if p["page"] not in ("skill", "licences")]
if pages[:2] != ["song", "changes"] or len(pages) < 7:
    bad.append(f"guide lists {pages}")
for page in pages + ["skill"]:
    if len(run(room, ["guide", page])["page"]) > 12000:
        bad.append(f"{page}: too long for one look")
for page in pages:
    folder = new_folder("page_" + page)
    if page != "song":
        song(folder)
    text = run(folder, ["guide", page])["page"]
    scripts = re.findall(r"```py\n(.*?)```", text, re.S)
    if scripts:
        open(os.path.join(folder, "listen.py"), "w").write(scripts[0])
    told = []
    for words in commands_in(text):
        if words[0] == "python3":
            ran += 1
            done = subprocess.run([sys.executable, "-I", "-X", "utf8", *words[1:]], cwd=folder, capture_output=True, text=True)
            told.append(done.stdout)
            if done.returncode or not done.stdout:
                bad.append(f"{page}: {' '.join(words)}: {done.stderr[-300:]}")
        else:
            run(folder, words)
    if page == "imitate":
        like_the_recording(told)
    # Every change that stands alone in a table or a sentence is a real one.
    alone = [c for c in re.findall(r"`(\{\"(?:set|add|drop|rename)\".*?\})`(?=[ ,.;:|\n]|$)", text) if "..." not in c]
    for change in alone:
        try:
            json.loads(change)
        except ValueError:
            bad.append(f"{page}: no JSON: {change}")
            continue
        if change:
            fresh = new_folder(f"{page}_{ran}")
            song(fresh)
            if "live_room_kit" in change:
                run(fresh, ["add", "night", "live_room_kit", "--notes", "[[0,1,36,100]]"])
            if '"voice' in change:
                run(fresh, ["add", "night", "voice.wav", "--track", "voice"])
            # What takes something away again needs it first.
            for need in ['{"set":"bass.mute","to":true}', '{"add":"bass","note":[8.25,1,40,100]}', '{"add":"bass.after","item":{"as":"far2","do":"room","add":0.3}}', '{"set":"bass.locked","to":true}']:
                if ("mute" in change and "mute" in need) or ("locked" in change and '"drop"' in change and "locked" in need):
                    run(fresh, ["change", "night", need])
            if '"as":"far"' in change:
                run(fresh, ["change", "night", '{"drop":"bass.after"}'], must=False)
            if "bass.after.far" in change and '"add":' not in change[:7]:
                run(fresh, ["change", "night", '{"add":"bass.after","item":{"as":"far","do":"room","add":0.3}}'], must=False)
            run(fresh, ["change", "night", change])

# The pieces of a description in the pages of sounds and effects: each is put into a sound, that into a song, and the song is heard.
def in_a_song(name, sound, more=(), notes="[[0,1,60,100],[2,1,64,90]]"):
    fresh = new_folder("piece_" + name)
    song(fresh)
    sound = {"title": "It", "rules": 2, "knobs": {}, **sound}
    run(fresh, ["change", "night", json.dumps({"set": "sounds.it", "to": sound}), json.dumps({"set": "lines.it_notes", "to": json.loads(notes)}), json.dumps({"set": "parts.it", "to": {"sound": "it", "line": "it_notes"}}), *map(json.dumps, more)])
    if not run(fresh, ["measure", "night", "it"]).get("peak_db", -99) > -80:
        bad.append(f"{name}: is not heard")


plain = {"voice": [{"as": "open", "do": "gate"}, {"as": "wave", "do": "saw"}], "out": "wave * open * 0.1", "ends": "open"}
page_sound, page_effects = ("\n".join(run(folder, ["guide", p])["page"] for p in some) for some in (("sound", "blocks", "kit", "strings"), ("effects", "effects-each", "microphones")))


def fragment(text, begins, ends):
    """The one piece of the page that begins and ends so, as JSON."""
    at = text.find(begins)
    if at < 0 or text.find(begins, at + 1) >= 0:
        bad.append(f"the page has not one piece that begins {begins}")
        return None
    return json.loads("{" + text[at:text.index(ends, at) + len(ends)].replace("[...]", '["..."]') + "}")


in_a_song("peak", {**plain, "made_for": json.loads(re.search(r"`(\{\"peak\": -?\d+\})`", page_sound)[1]), "after": [{"as": "bend", "do": "push", "amount": 0.3}]})
in_a_song("away", {**plain, "after": json.loads("[" + re.search(r'`(\{"as": "away".*?\})`', page_sound)[1] + "]")})
kit = fragment(page_sound, '"kit": {"36"', "}}")
if kit:
    life = [{"as": "amp", "do": "fall", "time": 300}, {"as": "life", "do": "fall", "time": 200}, {"as": "wave", "do": "sine"}]
    for drum in kit["kit"].values():
        if drum["voice"] == ["..."]:
            drum.update(voice=life, out=f"wave * {drum['ends']} * 0.2")
        if "after" in drum:
            drum["after"] = [{"as": "warmth", "do": "color", "amount": 0.2}]
    in_a_song("kit", kit, notes="[[0,1,36,100],[1,1,46,90],[2,1,42,90]]")
own = fragment(page_sound, '"hands": 0.5, "kit"', '"low": 130}]')
if own:
    in_a_song("real_kit", own, notes="[[0,0.1,36,100],[1,0.1,42,70]]")
live = fragment(page_effects, '"after": [\n  {"as": "glue"', '"hears": "glue"}]')
if live:
    in_a_song("live_room", {**plain, **live})
in_time = re.search(r'`("hz": "tempo \* 2", "start": "beat \* 2")`', page_sound)[1]
in_a_song("in_time", {**plain, "voice": [*plain["voice"], {"as": "slow", "do": "swing", **json.loads("{" + in_time + "}")}], "out": "wave * open * (1 + slow * 0.5) * 0.1"})
words = fragment(page_sound, '"words": {"growl"', "0.01}}")
if words:
    knobs = {"cutoff": {"low": 100, "high": 9000, "start": 800, "scale": "log"}, "fm": {"low": 0, "high": 4, "start": 1}}
    in_a_song("words", {**plain, **words, "knobs": knobs, "voice": [*plain["voice"], {"as": "soft", "do": "low", "in": "wave * fm", "cutoff": "cutoff"}], "out": "soft * open * 0.1"}, notes='[[0,1,40,100,"yes"],[2,1,43,90,"abb"]]')
drawn = re.search(r'`"drawn": (\{"wear": .*?\})`', page_effects + page_sound)
in_a_song("drawn", {**plain, "knobs": {"wear": {"low": 0, "high": 1, "start": 0.2}}, "after": [{"as": "tape", "do": "color", "amount": "wear"}]}, [{"set": "it.drawn", "to": json.loads(drawn[1])}])
pieces = fragment(page_effects, '"pieces": {"drive"', '"drive_dirt"}]')
if pieces:
    in_a_song("pieces", {**plain, **pieces, "knobs": {"drive_dirt": {"low": 0, "high": 1, "start": 0.4}}})
for n, (effect, inputs) in enumerate(re.findall(r"`(tremble|worn_echo|echo)` \(only in `after`\) \|.*?`(\"(?:hz|seconds|beats)\": \"[^`]*)`", page_effects)):
    in_a_song(f"with_the_song_{n}", {**plain, "after": [{"as": "it_fx", "do": effect, **json.loads("{" + inputs + "}")}]})
# What nobody ran is told, so that nothing hides here.
unrun = [f for f in re.findall(r"`(\"\w+\": [^`]*)`", page_sound + page_effects) if f != in_time and not f.startswith('"drawn"') and not re.match(r'"(hz|seconds|beats)": "', f)]
for f in unrun:
    if f not in ('"rules": 2', '"detune": 10', '"hears": "dry"', '"into": "GROUP"'):
        bad.append(f"no check runs this piece of a page: {f}")
in_a_song("detune", {**plain, "voice": [plain["voice"][0], {"as": "wave", "do": "saw", "detune": 10}]})
in_a_song("hears_dry", {**plain, "after": [{"as": "top", "do": "highs", "hz": 200}, {"as": "bottom", "do": "lows", "hz": 200, "hears": "dry"}]})

# The file for agents is the page, with a head.
skill = run(folder, ["guide", "skill"])["page"]
if not skill.startswith("---\nname: phyzome\ndescription: ") or run(folder, ["guide", "song"])["page"].strip() not in skill:
    bad.append("the skill is not the page of the song with a head")

# The number, in each way somebody may ask for it.
for words_ in (["version"], ["--version"], ["-V"], ["about"]):
    said = run(folder, words_)
    if not re.fullmatch(r"\d+\.\d+\.\d+", said.get("number", "")) or not said.get("made_from"):
        bad.append(f"{words_}: no number")

# Whoever mistypes is told where all of them stand, and the nearest one.
for typed, meant in [("rendr", "render"), ("hlep", "help"), ("chnage", "change"), ("finnish", "finish"), ("sound", "sounds"), ("vesion", "version"), ("qqqq", ""), ("--halp", ""), ("-x", ""), ("Render", "render"), ("copybars", "copy-bars")]:
    said = run(folder, [typed], must=False)
    if said["ok"] or "phyzome help" not in said["do"] or (meant and f"did you mean phyzome {meant}?" not in said["do"]):
        bad.append(f"{typed}: {said}")
for command in [c["command"] for c in run(folder, ["help"])["commands"]]:
    said = run(folder, [command, "a", "b", "--nonsense"], must=False)
    if "phyzome help" not in said["do"] and "did you mean" not in said["do"] and "for example" not in said["do"]:
        bad.append(f"{command} --nonsense: {said}")

# Nothing speaks of what is not there: no other program of ours, no site, no days before the first version.
everything = " ".join([json.dumps(run(folder, ["help"]))] + [json.dumps(run(folder, ["help", c["command"]])) for c in run(folder, ["help"])["commands"]] + [run(folder, ["guide", p])["page"] for p in pages + ["skill"]] + [json.dumps(run(folder, ["sounds"]))])
# A sound may be brought along that needs an instrument this version does not have: it is refused in words.
for word in ("tine", "bar", "strings"):
    fresh = new_folder("without_" + word)
    song(fresh)
    said = run(fresh, ["change", "night", json.dumps({"set": "sounds.it", "to": {"title": "It", "rules": 2, "knobs": {}, "voice": [{"as": "keys", "do": word}], "out": "keys"}}), json.dumps({"set": "parts.it", "to": {"sound": "it", "line": "none"}}), json.dumps({"set": "lines.none", "to": []})], must=False)
    if said["ok"] or "built without it" not in said["why"]:
        bad.append(f"{word}: {said}")
for word in ("studio", "felt", "blood", "private", "shared sound", "website", "renew", "202", "old command line"):
    if word in everything.lower():
        bad.append(f"the help says {word}: ...{everything[max(0, everything.lower().index(word) - 60):everything.lower().index(word) + 60]}")

# Each track as a file.
fresh = new_folder("each")
song(fresh)
said = run(fresh, ["render", "night", "single.wav", "--each", "--bars", "1-2"])
if sorted(os.path.basename(t["file"]) for t in said.get("tracks", [])) != ["single-bass.wav", "single-keys.wav", "single-kick.wav"] or not all(os.path.exists(t["file"]) and t["peak_db"] > -60 for t in said["tracks"]):
    bad.append(f"render --each: {said}")

# Help of every command, and its example, in the order of the table.
folder = new_folder("help")
song(folder)
run(folder, ["new", "other"])
for entry in run(folder, ["help"])["commands"]:
    about = run(folder, ["help", entry["command"]])
    words = shlex.split(about["example"])[1:]
    if entry["command"] == "new":
        words[1] = "third"
    if entry["command"] == "add":
        words[words.index("--track") + 1] = "bass2"
    if entry["command"] == "redo":
        run(folder, ["undo", "night"])
    run(folder, words)
    if entry["command"] == "restore":
        run(folder, ["undo", "night"])

# Every way help knows, on a song that has what the examples speak of.
ways = []
source = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../src/made_how.blood")).read()
for id_ in re.findall(r'How \{ id: "(\w+)"', source):
    ways += run(folder, ["help", id_])["ways"]
for way in ways:
    if not way.get("changes"):
        continue
    fresh = new_folder("way_" + way["id"])
    song(fresh)
    run(fresh, ["change", "night", json.dumps({"drop": "bass.after"})], must=False)
    run(fresh, ["change", "night", '{"set":"sounds.warm","to":{"title":"Warm","rules":2,"knobs":{"tone":{"low":100,"high":4000,"start":800}},"main":["tone"],"voice":[{"as":"amp","do":"gate"},{"as":"wave","do":"saw"},{"as":"soft","do":"low","in":"wave","cutoff":"tone"}],"out":"soft * amp * 0.1","ends":"amp"}}', '{"set":"sounds.other","to":{"title":"Other","rules":2,"knobs":{},"voice":[{"as":"open","do":"gate"},{"as":"wave","do":"saw"}],"out":"wave * open * 0.1","ends":"open"}}', '{"set":"lines.low","to":[[0,1,40,100],[4,1,41,100]]}', '{"set":"parts.lead","to":{"sound":"warm","line":"low"}}', '{"set":"parts.second","to":{"sound":"other","line":"low"}}', '{"set":"parts.third","to":{"sound":"other","line":"low"}}', '{"set":"sounds.bass","to":{"title":"Bass","rules":2,"knobs":{},"voice":[{"as":"open","do":"gate"},{"as":"wave","do":"sine"}],"out":"wave * open * 0.1","ends":"open"}}', '{"set":"beats","to":256}'])
    if way["id"] == "recording" or way["id"].startswith("take_"):
        run(fresh, ["add", "night", "voice.wav", "--track", "voice"])
    if way["id"] == "take_to_track":
        run(fresh, ["add", "night", "voice.wav", "--track", "voice2"])
    if way["id"] == "group":
        run(fresh, ["change", "night", '{"set":"parts.hat","to":{"sound":"warm","line":"low"}}'])
    for change in way["changes"]:
        run(fresh, ["change", "night", change])

# Every page there is, and every ready sound: added, looked at, changed at its first knob, heard.
for page in pages + ["skill", "licences"]:
    if len(run(folder, ["guide", page])["page"]) < 500:
        bad.append(f"{page}: hardly a page")
for sound in run(folder, ["sounds"])["sounds"]:
    fresh = new_folder("sound_" + sound["id"])
    run(fresh, ["new", "night", "--bars", "2"])
    low = int(sound["keys"].split(" ")[0])
    run(fresh, ["add", "night", sound["id"], "--track", "it", "--notes", f"[[0,1,{low},100],[1,1,{low + 2 if sound.get('drums') else low + 7},100]]"])
    seen = run(fresh, ["show", "night", "it"])
    if bool(sound.get("drums")) != bool(seen.get("drums")):
        bad.append(f"{sound['id']}: show and sounds do not say the same of its drums")
    if seen.get("knobs"):
        k = seen["knobs"][0]
        run(fresh, ["change", "night", json.dumps({"set": k["place"], "to": k["to"]})])
    if not run(fresh, ["measure", "night"]).get("peak_db", -99) > -60:
        bad.append(f"{sound['id']}: is not heard")

# The same ready sounds from their files in the source: the same song and, to the byte, the same WAV as by name.
here = os.path.dirname(os.path.abspath(__file__))
source = next((f for f in (os.path.join(here, "../sounds"), os.path.join(here, "../../../sounds")) if os.path.exists(os.path.join(f, "list.json"))), None)
if not source:
    bad.append("the folder of the ready sounds is not there")
else:
    for sound in run(folder, ["sounds"])["sounds"]:
        fresh, heard = new_folder("from_file_" + sound["id"]), []
        low = int(sound["keys"].split(" ")[0])
        for name, what in (("named", sound["id"]), ("filed", os.path.join(source, sound["id"] + ".json"))):
            run(fresh, ["new", name, "--title", "it", "--bars", "1"])
            run(fresh, ["add", name, what, "--notes", f"[[0,1,{low},100],[2,1,{low + 2 if sound.get('drums') else low + 7},80]]"])
            run(fresh, ["render", name, name + ".wav"])
            try:
                heard.append((json.load(open(os.path.join(fresh, name, "song.json"), encoding="utf-8")), open(os.path.join(fresh, name + ".wav"), "rb").read()))
            except OSError:
                heard.append(None)
        if None in heard or heard[0] != heard[1]:
            bad.append(f"{sound['id']}: its file in the source is not the same as the ready sound")

# Whoever pastes a line gets only the command: the shell of the Mac takes a # behind it for more words, not for a comment.
top = os.path.dirname(os.path.normpath(source)) if source else here
top = os.path.dirname(top) if os.path.basename(top) == "command" else top
pages_seen = 0
for where, inside, files in os.walk(top):
    inside[:] = [d for d in inside if not d.startswith(".") and d != "build"]
    for file in files:
        if file.endswith(".md"):
            pages_seen += 1
            for kind, block in re.findall(r"^[ ]*```(\w*)[^\n]*\n(.*?)^[ ]*```", open(os.path.join(where, file), encoding="utf-8").read(), re.S | re.M):
                for line in block.splitlines() if kind in ("", "sh", "bash", "zsh", "console") else []:
                    if re.search(r"(^|\s)#", line):
                        bad.append(f"{os.path.relpath(os.path.join(where, file), top)}: a comment where a command is copied: {line}")
if not pages_seen:
    bad.append("no page was looked at for comments behind commands")

# A crash dies away in every kit as it does by itself: a press that lifts what is soft would leave its high tones ringing on.
def falls(path):
    """How many dB there are less between 2.5 and 5 kHz, 1.7 seconds on."""
    with wave.open(path) as w:
        wide, sides = w.getsampwidth(), w.getnchannels()
        raw = w.readframes(96000)
    turn = 2 * math.pi * 3500 / 48000
    side = math.sin(turn) * 2500 / 3500 / 2
    b, a1, a2 = side / (1 + side), -2 * math.cos(turn) / (1 + side), (1 - side) / (1 + side)
    power, x1, x2, y1, y2 = [1e-12, 1e-12], 0, 0, 0, 0
    for i in range(len(raw) // wide // sides):
        x = int.from_bytes(raw[i * wide * sides:][:wide], "little", signed=True) / 256 ** wide
        y = b * (x - x2) - a1 * y1 - a2 * y2
        x1, x2, y1, y2 = x, x1, y, y1
        if 2400 <= i < 12000: power[0] += y * y
        if 84000 <= i < 93600: power[1] += y * y
    return 10 * math.log10(power[0] / power[1])


for kit in ("real_cymbals", "live_room_kit", "dry_kit", "old_soul_kit"):
    folder = new_folder("crash_" + kit)
    run(folder, ["new", "s", "--tempo", "60", "--bars", "1"])
    run(folder, ["add", "s", kit])
    run(folder, ["change", "s", json.dumps({"set": "lines.crash", "to": [[0, 0.5, 49, 110]]}), json.dumps({"set": f"parts.{kit}", "to": {"sound": kit, "line": "crash"}})])
    run(folder, ["render", "s", "s.wav"])
    if os.path.exists(folder + "/s.wav") and (less := falls(folder + "/s.wav")) < 16: bad.append(f"{kit}: a crash rings on, only {less:.1f} dB less after 1.7 seconds")

# Where the page of the source stands beside the program: does it say how many ready sounds there are?
beside = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../README.md")
if os.path.exists(beside):
    has, says = len(run(folder, ["sounds"])["sounds"]), re.findall(r"(\d+) ready sounds", open(beside, encoding="utf-8").read())
    if says != [str(has)]: bad.append(f"README.md says {says} ready sounds, and there are {has}")

print(f"{ran} commands run, {len(bad)} wrong")
for x in bad:
    print("- " + x)
sys.exit(1 if bad or ran < 200 else 0)
