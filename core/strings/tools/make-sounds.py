#!/usr/bin/env python3
"""Writes the ready sounds with plucked and bowed strings into ../sounds.
   python3 -I strings/tools/make-sounds.py
What is here is the one place for them. list.json says how they are found."""
import json, os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../sounds")


def knob(name, low, high, start, ends, **more): return {"name": name, "low": low, "high": high, "start": start, **more, "ends": ends}


ROOM = knob("Room", 0, 1, 0.2, ["dry", "far"])
AIR = {"as": "air", "do": "room", "add": "room * 0.6", "time": 0.7, "damp": 0.35, "low": 130}


def guitar(title, string, gain, **told):
    knobs = {"place": knob("Place", 0.06, 0.45, 0.17, ["at the bridge, thin", "over the neck, round"], scale="log"), "touch": knob("Touch", -4, 4, 0, ["soft fingertip", "hard nail"], unit="dB"),
             "palm": knob("Palm", 0, 1, 0, ["open", "damped by the hand"]), "ring": knob("Ring", 0.25, 2, 1, ["short", "long"], scale="log"), "open": knob("Open strings", 0, 3, 1, ["silent", "ring along"]), "room": ROOM}
    voice = [{"as": "string", "do": "pluck", "string": string, "place": "place", "tone": "touch", "palm": "palm", "ring": "ring", **told}]
    return {"title": title, "rules": 2, "knobs": knobs, "main": list(knobs), "voice": voice, "out": f"string * {gain}", "ends": "string", "after": [{"as": "others", "do": "open_strings", "add": "open"}, AIR]}


def bowed(title, string, gain):
    knobs = {"bow": knob("Bow", -0.5, 0.5, 0, ["barely moves", "all of it"]), "vibrato": knob("Vibrato", 0, 3, 1, ["none", "wide"]), "pace": knob("Pace", 0.6, 1.5, 1, ["slow", "nervous"]),
             "weight": knob("Weight", 0.15, 0.85, 0.5, ["whispers", "digs in"]), "place": knob("Place", 0, 1, 0.5, ["over the neck, soft", "at the bridge, sharp"]), "hair": knob("Hair", 0, 3, 1, ["clean", "scrapes"]), "slide": knob("Slide", 2, 200, 12, ["at once", "slowly"], unit="ms", scale="log"), "room": ROOM}
    voice = [{"as": "string", "do": "bow", "string": string, "loud": "bow", "vibrato": "vibrato", "pace": "pace", "weight": "weight", "place": "place", "hair": "hair"}]
    return {"title": title, "rules": 2, "knobs": knobs, "main": list(knobs)[:6], "glide": "slide", "voice": voice, "out": f"string * {gain}", "ends": "string", "after": [AIR]}


for name, sound in {"steel_guitar": guitar("Steel Guitar", "steel", 4), "steel_strum": guitar("Steel Strum", "steel", 2.5, snap=0, reach=14, release=350), "nylon_guitar": guitar("Nylon Guitar", "nylon", 4, release=350), "violin": bowed("Violin", "violin", 0.6)}.items():
    with open(os.path.join(OUT, name + ".json"), "w", encoding="utf-8") as f: f.write(json.dumps({"name": name, "by": "PHYZOME", "licence": "CC0-1.0", "set": {}, "sound": sound}, ensure_ascii=False) + "\n")
