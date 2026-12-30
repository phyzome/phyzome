#!/usr/bin/env python3
"""A first recording, step by step and click by click: does the take lie where it was begun, and does Play play it?

    scripts/check-start.py PROGRAM [WORD] [--at-once N] [--bars 0|1|2]

Silent, on a card of memory, in a new song that holds nothing else: what is heard at Play is the take. Opens no input.
With WORD only the courses that have it in their name. The card keeps real time, so a course mostly waits: N of them (6 if
nothing is said) go on side by side, each in a folder of its own. --bars: so many bars of clicks before each take, chosen as in Settings.
"""
import concurrent.futures, json, os, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from window_try_places import closed

AT_ONCE = 6
if "--at-once" in sys.argv:
    i = sys.argv.index("--at-once")
    AT_ONCE = max(int(sys.argv[i + 1]), 1)
    del sys.argv[i:i + 2]
BARS = 1
if "--bars" in sys.argv:
    i = sys.argv.index("--bars")
    BARS = int(sys.argv[i + 1])
    del sys.argv[i:i + 2]
program, only = os.path.abspath(sys.argv[1]), sys.argv[2] if len(sys.argv) > 2 else ""
COURSES = []

# As somebody new would do it: the part, Choose input, the second number. The small window stays open until something else is clicked.
CHOOSE = ["wait 300", "menu Go to Track/voice", "wait 200", "press the input button", "wait 200", "menu Microphone/Made-up interface, Input 2", "wait 1500", "menu Count In/" + ("None", "One Bar", "Two Bars")[BARS]]
RULER, BEGINS = ["click 366 121", "wait 200", "state line"], 32.0
LATE, NEAR_END = ["click 1421 121", "wait 200", "state line"], 252.0
RECORD = STOP = "press the record button"
PLAY, UNDO = "key space", "key cmd+z"
THROUGH = "click 227 706"
TAKE = [RECORD, "wait 6000", STOP]


def goes(steps, case="", between=None):
    """Gives the song's pieces, the states and what left the card, block by block."""
    with tempfile.TemporaryDirectory() as d:
        hand, ear, go = (os.path.join(d, n) for n in ("hand.txt", "ear.txt", "go"))
        home = os.path.join(d, "Mine")
        first = os.path.join(d, "song.json")
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        open(first, "w").write(open(os.path.join(root, "tests/studio/new-song.json")).read())

        def run(path, lines, **more):
            open(hand, "w").write("\n".join(closed(lines)) + "\n")
            p = subprocess.Popen([program, path, "--pretend-card", *(["--pretend-case", case] if case else []), "--pretend-ear", ear, "--quiet", "--size", "1440x900", "--hand", hand],
                                 stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            got = {}
            for l in p.stdout:
                f = l.rstrip("\n").split("\t")
                if f[0] == "state":
                    got[f[1]] = {"plays": f[6], "beat": float(f[7].split()[1]), "bar": f[-1]}
                    if f[1] == "go" and between:
                        between(home)
                        open(go, "w").close()
            err = p.stderr.read()
            if p.wait(60):
                got["ended"] = err[-300:]
            return got
        run(first, ["wait 300", f"menu New… = {home}", "wait 400", "menu New Audio Track", "wait 600"])
        song = os.path.join(home, "song.json")
        got = run(song, [s.replace("GO", go) for s in steps])
        where = home if os.path.exists(song) else home + " new"
        now = json.load(open(os.path.join(where, "song.json")))
        pieces = [q for l in now["lines"].values() for q in l if isinstance(q, dict)]
        wavs = [f for a, _, fs in os.walk(d) for f in fs if f.endswith(".wav")]
        out = [float(l.split("\t")[0]) for l in open(ear) if not l.startswith("did")] if os.path.exists(ear) else []
        return pieces, got, out, wavs, os.path.exists(home)


def look(name, *how):
    if only in name:
        COURSES.append((name, how))


def looked(steps, says, case="", between=None):
    pieces, got, out, wavs, home = goes(steps, case, between)
    bad = [f"ended: {got['ended']}"] if "ended" in got else []
    return bad + says(pieces, got, out, wavs, home)


def lie(pieces, *beats):
    at = sorted(round(q["at"], 3) for q in pieces)
    return [] if at == sorted(beats) else [f"the takes lie at {at} and not at {sorted(beats)}"]


def bar(got, state, words, there=True):
    said = got.get(state, {}).get("bar", "no such state")
    return [] if (words in said) == there else [f"at '{state}' the bar says: {said}"]


def line(got, state, beat):
    at = got.get(state, {}).get("beat")
    return [] if at is not None and abs(at - beat) < 0.01 else [f"at '{state}' the line stands at {at} and not at {beat}"]


def heard(got, out):
    """At Play the line goes on from the take, and the take is what comes out in the last second."""
    p = got.get("plays", {})
    bad = [] if p.get("plays") == "playing" and BEGINS < p.get("beat", 0) < BEGINS + 6 else [f"Play: {p}"]
    return bad + ([] if max(out[-700:], default=0) > 0.005 else ["the take is not heard at Play"])


look("the first take, as the start text says it", CHOOSE + RULER + TAKE + ["wait 900", "state kept", PLAY, "wait 1500", "state plays"],
     lambda p, g, o, w, h: line(g, "line", BEGINS) + lie(p, BEGINS) + bar(g, "kept", "Take recorded") + line(g, "kept", BEGINS) + heard(g, o))
look("out again with Cmd Z, then a second one", CHOOSE + RULER + TAKE + ["wait 900", UNDO, "wait 600", "state out"] + TAKE + ["wait 900", "state kept", PLAY, "wait 1500", "state plays"],
     lambda p, g, o, w, h: line(g, "out", BEGINS) + lie(p, BEGINS) + heard(g, o) + ([] if len(w) == 2 else [f"files: {w}"]))
# The made-up voice swells and fades within four seconds. Without clicks this short take may lie where it is soft, and then the bar says that.
SOFT = "Kept. It was soft, so it plays"
look("to the end of the song", CHOOSE + LATE + [RECORD, f"wait {4300 + 1700 * BARS}", "state kept"],
     lambda p, g, o, w, h: lie(p, NEAR_END) + line(g, "kept", NEAR_END) + bar(g, "kept", "0 s of it", False) + ([] if BARS == 0 and SOFT in g.get("kept", {}).get("bar", "") else bar(g, "kept", "Take recorded")))
if BARS < 2:  # it comes out six seconds after the card began: with two bars that is still in the clicks
  look("the cable comes out", CHOOSE + RULER + [RECORD, "wait 9000", "state kept"],
     lambda p, g, o, w, h: lie(p, BEGINS) + line(g, "kept", BEGINS) + bar(g, "kept", "Kept. The input went away"), "pulled")
for ms in (0, 150, 350):  # the pause is 600 ms of real time, and a busy Mac makes these longer; its edge is in a test
    look(f"Stop pressed twice, {ms} ms apart", CHOOSE + RULER + TAKE + [f"wait {ms}", STOP, "wait 3000", "state kept"],
         lambda p, g, o, w, h: lie(p, BEGINS) + bar(g, "kept", "Take recorded") + ([] if len(w) == 1 else [f"files: {w}"]))
look("with a loop on, past its end, and Stop pressed twice", CHOOSE + ["down 366 104", "move 372 104", "move 378 104", "up 378 104", "wait 200"] + RULER + TAKE + ["wait 200", STOP, "wait 3000", "state kept"],
     lambda p, g, o, w, h: lie(p, BEGINS) + ([] if len(w) == 1 else [f"files: {w}"]))
if BARS:  # without clicks there is nothing to break off
  look("broken off in the clicks, then begun again", CHOOSE + RULER + [RECORD, "wait 900", STOP, "wait 900", "state off", RECORD, f"wait {1800 + 1700 * BARS}", "state sings", STOP, "wait 900"],
     lambda p, g, o, w, h: bar(g, "off", "nothing is recorded") + bar(g, "sings", "nothing is recorded", False) + lie(p, BEGINS))
look("the Mac asks, and the input opens", CHOOSE + ["wait 1500", "state open"],
     lambda p, g, o, w, h: bar(g, "open", "Input 2 is open"), "asks")
look("Through PHYZOME with a take in the part", CHOOSE + [THROUGH, "wait 300"] + RULER + TAKE + ["wait 900", PLAY, "wait 1500", "state plays"],
     lambda p, g, o, w, h: lie(p, BEGINS) + bar(g, "plays", "you do not hear yourself until Stop"))
look("the song's folder gets another name, then Record", CHOOSE + RULER + ["state go", "until GO"] + [RECORD, "wait 1500", "state kept"],
     lambda p, g, o, w, h: lie(p) + bar(g, "kept", "Not begun: ") + ([] if not w and not h else [f"made: {w}, the old folder is there: {h}"]), "", lambda home: os.rename(home, home + " new"))
look("a second take over the first, without a click in between", CHOOSE + RULER + TAKE + ["wait 1500"] + TAKE + ["wait 1200", "state kept", UNDO, "wait 600", "state out"],
     lambda p, g, o, w, h: lie(p, BEGINS) + bar(g, "kept", "voice. Cmd Z undoes that") + bar(g, "kept", "It covers ") + ([] if len(w) == 2 else [f"files: {w}"]))
for ms in (1300, 1900, 2500):
    look(f"the cable comes out in the clicks, or near them ({ms} ms)", CHOOSE + RULER + [f"wait {ms}", RECORD, "wait 7000", "state kept"],
         # Before the take has begun there is none to speak of: then it says that the input itself is gone.
         lambda p, g, o, w, h: ([] if not bar(g, "kept", "is gone or was changed. Choose the input again") and not p and not w else bar(g, "kept", "nput went away")) + bar(g, "kept", "it was stopped", False), "pulled")
look("Through PHYZOME after a take that covers another: Play still says that one does not hear oneself", CHOOSE + [THROUGH, "wait 300"] + RULER + TAKE + ["wait 1500"] + TAKE + ["wait 1200", "state kept", PLAY, "wait 1500", "state plays"],
     lambda p, g, o, w, h: bar(g, "kept", "It covers ") + bar(g, "plays", "you do not hear yourself until Stop"))
MUTE = ["click 100 148", "wait 100", "key m", "wait 200"]
look("Through PHYZOME, the take is muted at Play and let on while it plays: one hears oneself, and nothing else is said", CHOOSE + [THROUGH, "wait 300"] + RULER + TAKE + ["wait 900"] + MUTE + [PLAY, "wait 800", "key m", "wait 800", "state plays"],
     lambda p, g, o, w, h: bar(g, "plays", "do not hear yourself", False) + ([] if g.get("plays", {}).get("plays") == "playing" else ["it does not play"]))
if not COURSES:
    sys.exit("no course of this name")
count, wrong = len(COURSES), 0
with concurrent.futures.ThreadPoolExecutor(AT_ONCE) as pool:
    for (name, _), bad in zip(COURSES, pool.map(lambda c: looked(*c[1]), COURSES)):
        wrong += bool(bad)
        print(("WRONG  " if bad else "ok     ") + name + "".join("\n         " + b for b in bad), flush=True)
print(f"{count - wrong} of {count} courses good")
sys.exit(1 if wrong else 0)
