#!/usr/bin/env python3
"""Writes the ready sounds with real drums into ../sounds: three kits, which are one kit in three rooms, and each drum for a track of its own.
   python3 -I drums/tools/make-kits.py
What is here is the one place for them: where each drum stands, how loud it is, and what the rooms do. list.json says how they are found."""
import json, os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../sounds")
# Key: title, drum, its group, dB in the kit, dB of its close microphone; across, away and up in metres from the snare.
KIT = {36: ("Kick", "kick", "kick", -2.5, 0, 0, 0.59, 0.35), 38: ("Snare", "snare", "snare", 1, 0, 0, 0, 0.65),
       41: ("Low tom", "low_tom", "toms", -1.5, 0, 0.55, 0.2, 0.68), 45: ("Middle tom", "mid_tom", "toms", 2, 0, 0.15, 0.48, 0.86), 48: ("High tom", "high_tom", "toms", 5.5, 0, -0.17, 0.42, 0.88),
       42: ("Shut hat", "shut_hat", "hats", -3.5, -6, -0.42, -0.08, 0.92), 44: ("Foot hat", "foot_hat", "hats", -3.5, -6, -0.42, -0.08, 0.92),
       46: ("Open hat", "open_hat", "hats", -3.5, -6, -0.42, -0.08, 0.92), 54: ("Half open hat", "half_hat", "hats", -3.5, -6, -0.42, -0.08, 0.92),
       49: ("Crash", "crash", "cymbals", 2, -8, -0.58, 0.44, 1.4), 51: ("Ride", "ride", "cymbals", 0, -5, 0.57, 0.68, 1.05), 53: ("Bell of the ride", "bell", "cymbals", 0, -5, 0.57, 0.68, 1.05)}
HATS = [42, 44, 46, 54]
# How long a hat that is struck again takes to be still, ms: the shut ones hold the plates at once.
MUTE = {"shut_hat": 70, "foot_hat": 70, "half_hat": 180, "open_hat": 500}


def knob(name, low, high, start, ends, **more): return {"name": name, "low": low, "high": high, "start": start, **more, "ends": ends}


SHAPE = {"size": knob("Size", 0.5, 2, 1, ["small and high", "large and low"], scale="log"), "ring": knob("Ring", 0.25, 2, 1, ["damped", "open"], scale="log"),
         "stick": knob("Stick", -1, 1, 0, ["soft", "hard"]), "even": knob("Even", 0, 1, 0, ["as played", "all alike"])}


def bell(name, hz, db, q=1): return {"as": name, "do": "bell_eq", "hz": hz, "db": db, "q": q}
def squeeze(over, ratio, attack, release, knee=8): return {"as": "held", "do": "squeeze", "over": over, "ratio": ratio, "attack": attack, "release": release, "knee": knee}
def press(over, ratio, attack, release): return {"as": "glue", "do": "press", "over": over, "ratio": ratio, "attack": attack, "release": release}


# A room beside the kit: it hears it, pressed by itself, and the kit comes back untouched.
def room(heard, before, after): return [{"as": "away", "do": "lift", "db": -60}, *before, {"as": "hall", "do": "room", "hears": "late" if before else heard, "add": 1, **after[0]}, *after[1:], {"as": "level", "do": "lift", "db": "40 * room - 40"}, {"as": "kit", "do": "blend", "hears": heard}]


LATE = [{"as": "late", "do": "echo", "hears": "warmth", "add": 1, "again": 0, "cutoff": 16000, "beats": "0.012 * tempo"}, {"as": "gone", "do": "lift", "db": -60}]
ROOMS = {
    "live_room_kit": dict(title="Live Room Kit", wide=1, walls=1, above=-4, room=0.8, gain=1.97,
        each={"kick": [bell("less_mud", 300, -2), bell("deep", 60, 2), squeeze(-17.9, 3, 15, 100)], "snare": [bell("less_mud", 380, -2), squeeze(-14.6, 3, 15, 150)], "toms": [bell("less_mud", 380, -2)],
              "plates": [{"as": "thin", "do": "cut", "from": 120}, bell("less_hard", 3500, -1.5, 0.7)]},
        after=[press(-15.1, 2, 30, 100), {"as": "warmth", "do": "color", "amount": 0.3}, *room("warmth", LATE, [dict(time=0.5, damp=0.25, low=130), bell("less_hard", 3500, -2), squeeze(-15.8, 8, 2, 60)])]),
    "dry_kit": dict(title="Dry Kit", wide=1, walls=0.25, above=-9, room=0.62, gain=1.97,
        each={"kick": [bell("less_mud", 300, -3), bell("deep", 60, 3), bell("click", 3000, 2), squeeze(-17.9, 4, 10, 80)], "snare": [bell("less_mud", 380, -2), bell("body", 200, 1.5), bell("crisp", 5000, 2), squeeze(-13.5, 5, 8, 150)],
              "toms": [bell("less_mud", 380, -3), bell("deep", 100, 2), bell("stick_end", 5000, 1.5)], "plates": [{"as": "thin", "do": "cut", "from": 250}, bell("less_hard", 3500, -1.5, 0.7), squeeze(-34, 2, 3, 90, 10)],
              # Pressed, a crash would ring on and on: it is only as much softer as the others are pressed.
              "crash": [{"as": "thin", "do": "cut", "from": 250}, bell("less_hard", 3500, -1.5, 0.7), {"as": "softer", "do": "lift", "db": -5.5}]},
        after=[press(-12.9, 1.8, 10, 140), {"as": "warmth", "do": "color", "amount": 0.2}, *room("warmth", [], [dict(time=0.25, damp=0.3, low=200)])]),
    "old_soul_kit": dict(title="Old Soul Kit", wide=0.3, walls=0.6, above=-6, room=0.74, gain=1.97,
        each={"kick": [bell("less_mud", 400, -2)], "snare": [bell("body", 200, 2), bell("less_crisp", 5000, -1)], "toms": [bell("less_mud", 400, -2)], "plates": [{"as": "softer", "do": "lift", "db": -3}, {"as": "dark", "do": "cut", "to": 9000}]},
        after=[{"as": "no_bass", "do": "cut", "from": 90}, press(-11.1, 4, 5, 150), {"as": "warmth", "do": "color", "amount": 0.5}, bell("bass_back", 80, 3), *room("bass_back", [], [dict(time=0.3, damp=0.6, low=150, high=6000)])]),
}


def struck(drum, out="hit"):
    hit = {"as": "hit", "do": "drum", "drum": drum, "size": "size", "ring": "ring", "stick": "stick", "even": "even", **({"mute": MUTE[drum]} if drum in MUTE else {})}
    return {"voice": [hit], "out": out, "ends": "hit"}


def save(name, sound):
    with open(os.path.join(OUT, name + ".json"), "w", encoding="utf-8") as f: f.write(json.dumps({"name": name, "by": "PHYZOME", "licence": "CC0-1.0", "set": {}, "sound": sound}, ensure_ascii=False) + "\n")


for name, r in ROOMS.items():
    knobs = {**SHAPE, "room": knob("Room", 0, 1, r["room"], ["close", "the whole room"]), "above": knob("Above", -40, 0, r["above"], ["only close", "from above"], unit="dB")}
    for g, t in (("kick", "Kick"), ("snare", "Snare"), ("toms", "Toms"), ("hats", "Hats"), ("cymbals", "Cymbals")): knobs[g] = knob(t, 0, 1.5, 1, ["off", "half as loud again"])
    kit = {}
    for key, (title, drum, group, db, close, across, away, up) in KIT.items():
        place = {"as": "stands", "do": "place", "across": round(across * r["wide"], 3), "away": away, "up": up, "close": close, "above": "above", "walls": r["walls"]}
        kit[str(key)] = {"title": title, **struck(drum, f"hit * {group} * {10 ** (db / 20) * r['gain']:.4f}"), **({"cuts": HATS} if key in HATS else {}), "after": [*(r["each"].get(drum) or r["each"].get(group) or r["each"]["plates"]), place]}
    save(name, {"title": r["title"], "rules": 2, "knobs": knobs, "main": ["size", "ring", "stick", "even", "above", "room"], "hands": 0.5, "kit": kit, "after": r["after"]})

for name, title, keys in (("real_kick", "Real kick", [36]), ("real_snare", "Real snare", [38]), ("real_toms", "Real toms", [41, 45, 48]), ("real_hats", "Real hats", HATS), ("real_cymbals", "Real cymbals", [49, 51, 53])):
    knobs = {**SHAPE, "room": knob("Room", 0, 1, 0.15, ["dry", "far"])}
    air = [{"as": "air", "do": "room", "add": "room * 0.6", "time": 0.5, "damp": 0.3, "low": 130}]
    kit = {str(k): {"title": KIT[k][0], **struck(KIT[k][1], f"hit * {10 ** (KIT[k][3] / 20):.4f}"), **({"cuts": HATS} if k in HATS else {})} for k in keys}
    save(name, {"title": title, "rules": 2, "knobs": knobs, "main": ["size", "ring", "stick", "even", "room"], "kit": kit, "after": air})
