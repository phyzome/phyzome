#!/usr/bin/env python3
"""Lays the source of the plugin's engine into a new folder.   lay.py FOLDER
Everything comes from this repository: the engine from core/, the guard for a stranger's file from studio/, the ready sounds from sounds/, and what only
the plugin needs from this folder. Nothing outside of FOLDER is written. Where a file has changed so that a piece is not found any more, it stops and names it."""
import json, re, shutil, sys, pathlib
here = pathlib.Path(__file__).resolve().parent; top = here.parent.parent
out = pathlib.Path(sys.argv[1])
if out.exists(): sys.exit(f"{out} is there already")
out.mkdir(parents=True)
for d in ["one", "amps", "voice", "lanes", "drums", "strings", "space"]: shutil.copytree(top / "core" / d, out / d, ignore=shutil.ignore_patterns("build", ".blood", "._*", ".DS_Store", "*_tests.blood"))
one = out / "one"
def edit(path, *pairs):
    t = path.read_text()
    for a, b in pairs:
        if t.count(a) != 1: sys.exit(f"{path.name}: this has to be there once, and is there {t.count(a)} times: {a.strip()}")
        t = t.replace(a, b)
    path.write_text(t)
# A plugin only calculates: no files, no clock, no store of versions.
for p in ["folder", "versions"]: shutil.rmtree(one / p)
edit(one / "package.blood", ("caps: [.Fs, .Env, .Stdio, .Clock]", "caps: []"))
# The flower, and the wheel.
for f in ["flower", "flower_tests", "home_key", "bend"]: shutil.copy(here / f"{f}.blood", one / "src")
edit(one / "src/player.blood", ("    lead: u64,\n    next_stop: u64,", "    lead: u64,\n    /// The wheel, in keys, at both ends of the row; and whether a note stands where it bent it. See bend.blood.\n    bend0: f32,\n    bend1: f32,\n    bent: bool,\n    next_stop: u64,"))
edit(one / "src/player_new.blood", ("        missed: 0,\n", "        missed: 0,\n        bend0: 0.0,\n        bend1: 0.0,\n        bent: false,\n"))
edit(one / "src/play.blood", ("        if joined { line_slides(mut q, s, count, d) }\n", "        if joined { line_slides(mut q, s, count, d) }\n        bent_row(mut q)\n"))

# Studio's guard for a stranger's file, word for word: opened_sound.blood up to where it goes into a song, and what it calls.
def app(name): return (top / f"studio/app/src/{name}.blood").read_text()
def fn(text, name):
    m = re.search(rf"^(priv )?(pub )?fn {name}\(", text, re.M)
    if not m: sys.exit(f"Studio has no function {name} any more")
    line = text[m.start():text.index("\n", m.start())]
    if line.rstrip().endswith("}") and line.count("{") == line.count("}"): return line + "\n"
    return text[m.start():text.index("\n}\n", m.start()) + 3]
guard = app("opened_sound")
guard = guard[:guard.index("/// The same for the thread beside the window")]
guard = guard.replace(fn(guard, "sound_file"), "")
guard = re.sub(r"(?:^///.*\n)+(?=\s*\n)", "", guard, flags=re.M)
edits, about, sums = app("new_edits"), app("share_about"), app("sum_steps")
more = [fn(edits, n) for n in ["short", "word_at", "name_at", "keys_at"]] + [fn(app("new_song"), "word_in"), fn(app("new_saving"), "fits"), fn(app("song_session"), "plain_number")]
more += [fn(about, n) for n in ["read_value", "with_field", "with_home_key", "about_drum", "volume_out", "fields_of"]]
more += re.findall(r"^const TRACK_(?:VOLUME|MOST): .*\n", about, re.M)
own = """
// ---- what it calls, from Studio's other files

struct LiveError { why: str }
const PIECE: u64 = 16384
// Studio remembers beside the song where a sound came from; a plugin has no song.
fn came_from(_file: std.json.Value, _preset: std.json.Value) -> str { "" }
fn home_key(sound: std.json.Value) -> Option<u64> { one.home_key(sound) }

"""
text = guard + own + "\n".join(more) + "\n" + sums[sums.index("\n", sums.index("namespace app")):]
text = text.replace("namespace app", "namespace plug", 1).replace("live.LiveError", "LiveError").replace("\"file|${app_ui.as_hex(word)}\"", "word")
# What the engine says of a mistake is for people who write sounds.
text, n = re.subn(r"\$\{one\.on_a_line\(at\)\} \$\{one\.on_a_line\(why\)\}", "there is a mistake in it, at ${one.on_a_line(at)}", text)
if not n: sys.exit("opened_sound.blood says a mistake in another way than before")
(out / "plug/src").mkdir(parents=True)
(out / "plug/src/stranger.blood").write_text(text)
shutil.copy(here / "plug.blood", out / "plug/src")
(out / "plug/package.blood").write_text("""Package {
    name: "plug"
    src: "src"
    caps: []
    deps: [
        Dep { name: "one", source: .Path { path: "../one" }, caps: [] },
        Dep { name: "takes", source: .Path { path: "../one/takes" }, caps: [] },
    ]
    ffi: Ffi { symbols: ["plug_*"] },
}
""")
(out / "workspace.blood").write_text('Workspace { members: ["plug", "one", "one/tape", "one/takes", "amps", "amps/push", "voice/tamer", "voice/opening", "voice/sung", "voice/doubles", "voice/retune", "space", "lanes", "drums", "strings"] }\n')

# The ready sounds as the command line takes them, by kind.
KINDS = {"Keys": ["evening_keys", "soaked_reel", "last_row", "sunday_organ"], "Mallets": ["blushing_bells", "bronze_bell"], "Plucked": ["paper_harp", "thaw_box", "glass_steps"], "Bass": ["round_bass", "warm_lap", "long_boom", "prowler", "sour_line"],
         "Pads": ["sunrise_pad", "small_choir", "hall_stab"], "Leads": ["silver_voice", "brass_section"], "Strings": ["steel_guitar", "steel_strum", "nylon_guitar", "violin"], "Drums": ["wood_kick", "wood_snare", "thin_hat", "dusty_clap", "real_kick", "real_snare", "real_toms", "real_hats", "real_cymbals"], "Drum machines": ["deep_kit", "punch_kit", "dusty_kit"], "Drum kits": ["live_room_kit", "dry_kit", "old_soul_kit"], "Effects": ["swarm", "outer_hatch", "lift_off"]}
rules = int(re.search(r"const RULES: u64 = (\d+)", (one / "src/rules.blood").read_text())[1])
listed = {s["id"]: s for s in json.loads((top / "sounds/list.json").read_text())}; ready = []
missing = set(listed) ^ {i for ids in KINDS.values() for i in ids}
if missing: sys.exit(f"lay.py has no kind for these sounds, or they are gone: {sorted(missing)}")
def in_order(o): return dict(sorted(o.items(), key=lambda kv: (0, int(kv[0])) if kv[0].isdigit() else (1, 0)))  # the drums of a kit by their keys, as make-tables.mjs has them
for kind, ids in KINDS.items():
    for s in (s for s in listed.values() if s["id"] in ids):
        file = json.loads((top / f"sounds/{s['id']}.json").read_text(), object_hook=in_order); sound = file["sound"]
        preset = {"preset": 1, "name": s["id"], "set": file["set"], "sound": {"title": sound["title"], "rules": rules, **{k: v for k, v in sound.items() if k != "title"}}}
        ready.append(dict(id=s["id"], title=s["title"], kind=kind, alone="glide" in sound, low=float(s["keys"][0]), high=float(s["keys"][1]), gain=round(float(s.get("gain", 1)), 6), preset=json.dumps(preset, ensure_ascii=False, separators=(",", ":"))))
(out / "ready.json").write_text(json.dumps(ready, ensure_ascii=False, indent=0))
print("laid", len(ready), "ready sounds,", sum(1 for _ in out.rglob("*.blood")), "files")
