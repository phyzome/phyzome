#!/usr/bin/env python3
"""How long a song of usual size takes: eight tracks, 96 bars at 96 beats a minute, four minutes. Once each.

  python3 -I command/test/speed.py PHYZOME EMPTY_FOLDER
"""
import json, os, subprocess, sys, time

program, room = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
os.makedirs(room, exist_ok=True)
if os.listdir(room): sys.exit(f"{room} is not empty")
os.chdir(room)


def run(*words):
    began = time.monotonic()
    p = subprocess.run([program, *words, "--json"], capture_output=True, text=True)
    took = time.monotonic() - began
    if p.returncode: sys.exit(f"{words}"[:200] + p.stdout[:400] + p.stderr[:400])
    return took


run("new", "night", "--tempo", "96", "--bars", "96")
beats = 96 * 4
for sound, notes in {
    "round_bass": [[b, 0.9, 33 + b // 16 % 4 * 2, 100] for b in range(beats)],
    "sunrise_pad": [[b, 15, k + b // 16 % 4, 70] for b in range(0, beats, 16) for k in (57, 60, 64, 67)],
    "evening_keys": [[b + 0.5, 1.4, k, 80] for b in range(0, beats, 2) for k in (60, 64, 69)],
    "glass_steps": [[b / 2, 0.4, 69 + b * 5 % 12, 75] for b in range(beats * 2)],
    "silver_voice": [[b, 3, 72 + b * 7 % 9, 90] for b in range(0, beats, 4)],
    "punch_kit": [[b / 4, 0.2, 36 if b % 8 == 0 else 38 if b % 8 == 4 else 42, 60 + b % 3 * 20] for b in range(beats * 4)],
    "small_choir": [[b, 7, k, 60] for b in range(0, beats, 8) for k in (64, 67, 72)],
    "paper_harp": [[b + 0.25, 0.5, 64 + b * 3 % 20, 70] for b in range(beats)],
}.items(): run("add", "night", sound, "--notes", json.dumps(notes))
for what in (["render", "night", "v.wav"], ["finish", "night", "f.wav"], ["check", "night"], ["change", "night", '{"set":"bpm","to":96.5}'], ["version"]):
    t = run(*what)
    print(f"{what[0]}: {t:.4f} s" + (f", {240 / t:.0f} times as fast as it plays" if what[0] in ("render", "finish") else ""))
