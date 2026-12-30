#!/usr/bin/env python3
"""The words by which every check keeps Studio silent keep their promise: with them it opens no sound device and no input.

    scripts/check-silent.py PROGRAM         PROGRAM as `studio/scripts/build.sh` makes it, not signed for others and not behind a script

It starts the program with each of them, on a copy of a song, lets it play
and record, and puts `no-device.c` between it and the Mac. That one writes down whoever wants a device, and refuses. Before anything
else PROGRAM has to show that it is loaded into it.
"""
import glob, os, re, shutil, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from window_try_places import closed

program, here = os.path.abspath(sys.argv[1]), os.path.dirname(os.path.abspath(__file__))
tmp = tempfile.mkdtemp(prefix="silent-")
guard, asks, wrong = f"{tmp}/guard.dylib", f"{tmp}/asks", []
MAC = [w for f in ("AudioToolbox", "CoreAudio", "AVFoundation", "Foundation") for w in ("-framework", f)]
ALL = ["AudioComponentInstanceNew(0, 0)", "AudioUnitInitialize(0)", "AudioOutputUnitStart(0)", "AudioDeviceStart(0, 0)", "AudioDeviceCreateIOProcID(0, 0, 0, 0)", "AudioDeviceCreateIOProcIDWithBlock(0, 0, 0, 0)",
       "AudioQueueNewOutput(0, 0, 0, 0, 0, 0, 0)", "AudioQueueNewInput(0, 0, 0, 0, 0, 0, 0)", "AudioObjectSetPropertyData(0, 0, 0, 0, 0, 0)"]


def stop(why): shutil.rmtree(tmp); sys.exit(f"wrong: {why}")


def guarded(name, command):
    """How the program ended, and what the guard wrote down: "here" once, then all that was wanted."""
    log = f"{tmp}/{name}.log"
    r = subprocess.run(command, env={**os.environ, "DYLD_INSERT_LIBRARIES": guard, "NO_DEVICE_LOG": log}, capture_output=True, text=True, timeout=120)
    return r, open(log).read().split() if os.path.exists(log) else []


open(f"{tmp}/asks.m", "w").write("#import <AudioToolbox/AudioToolbox.h>\n#import <AVFoundation/AVFoundation.h>\n#include <dlfcn.h>\n#include <objc/runtime.h>\nint main(int n, char **a) {\n    if (n < 2) return 0;\n"
    + "".join(f"    if ({q} != -1) return 1;\n" for q in ALL) + "    Dl_info i;  // the question for the microphone is never asked here, only looked at: does the guard stand in its place?\n    if (!dladdr((void *)class_getMethodImplementation(object_getClass([AVCaptureDevice class]), @selector(requestAccessForMediaType:completionHandler:)), &i) || !strstr(i.dli_fname, \"guard.dylib\")) return 2;\n"
    + "    return 0;\n}\n")
subprocess.run(["clang", "-dynamiclib", *MAC, "-lobjc", "-o", guard, f"{here}/no-device.c"], check=True)
subprocess.run(["clang", "-w", *MAC, "-o", asks, f"{tmp}/asks.m"], check=True)
# First that all of it would be seen: a small program that wants everything there is, once it is known that the guard is there.
if guarded("small", [asks])[1] != ["here"]: stop("the guard is not loaded into a small program")
r, said = guarded("asks", [asks, "all"])
if r.returncode or said != ["here", *(q.split("(")[0] for q in ALL)]: stop(f"a small program that wants every device is not seen in all it does: {r.returncode} {said}")
# Then that it is loaded into PROGRAM, with a word that it does not know, so it ends at once.
r, said = guarded("unknown", [program, "--no-such-word"])
if said != ["here"]: stop(f"the guard is not loaded into {program} (it says {said}), so nothing was tried: only a plain program from studio/scripts/build.sh can be")

shutil.copy(f"{here}/../tests/studio/new-song.json", f"{tmp}/song.json")
PLAY = ["wait 300", "key space", "wait 1000", "state plays", "wait 500", "key space"]
RECORD = ["menu New Audio Track", "wait 300", "press the input button", "wait 200", "menu Microphone/Made-up interface, Input 2", "wait 1500",
          "key escape", "wait 200", "press the record button", "wait 4000", "press the record button", "wait 900"]
for name, steps in (("play", PLAY), ("record", PLAY + RECORD)): open(f"{tmp}/{name}.txt", "w").write("\n".join(closed(steps + ["state end"])) + "\n")
WORDS = {"--no-device": ["--no-device", "--hand", f"{tmp}/play.txt"], "--pretend-card": ["--pretend-card", "--quiet", "--hand", f"{tmp}/record.txt"],
         "--picture": ["--picture", f"{tmp}/a.png"]}
lists = []
for word, more in WORDS.items():
    r, said = guarded(word, [program, f"{tmp}/song.json", "--size", "1440x900", *more])
    if said[:1] != ["here"] or said.count("here") != 1: wrong.append(f"{word}: the guard says {said[:3]}")
    if set(said) - {"here", "list"}: wrong.append(f"{word}: it wants {sorted(set(said) - {'here', 'list'})}")
    if "list" in said: lists.append(word)
    # And that it did what a device would be wanted for.
    if r.returncode: wrong.append(f"{word}: the program stopped: {r.returncode} {r.stdout[-200:]} {r.stderr[-200:]}")
    if word == "--picture":
        if not os.path.exists(f"{tmp}/a.png") or open(f"{tmp}/a.png", "rb").read(4) != b"\x89PNG": wrong.append(f"{word}: there is no picture")
    elif not re.search(r"^state\tplays\t.*\tplaying\t", r.stdout, re.M) or "state\tend" not in r.stdout: wrong.append(f"{word}: it did not play")
    if word == "--pretend-card" and not glob.glob(f"{tmp}/**/*.wav", recursive=True): wrong.append(f"{word}: nothing was recorded")
shutil.rmtree(tmp)
print("\n".join("WRONG " + w for w in wrong) if wrong else f"ok {len(WORDS)} of {len(WORDS)}: no device and no input was opened or set. The question for the microphone was not tried, only that the guard stands in its place. The list of devices itself was read with: {', '.join(lists) or 'none'}; whether names or the default device were read is not looked at")
sys.exit(1 if wrong else 0)
