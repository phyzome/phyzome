"""Where the things for hearing oneself stand in the window: with the track panel closed, with it open in the panel."""
import os

OPEN = os.environ.get("PANEL", "closed") == "open"
# Written as the row at the foot has them: left the step there, right the same thing in the panel.
PLACES = {
    "down 248 672": "down 100 268", "move 300 672": "move 128 268", "move 364 672": "move 154 268", "up 364 672": "up 154 268",  # how loud
    "click 536 865": "click 207 308",      # an effect
    "click 816 525": "press Crunch",
    "click 569 875": "click 24 346",       # its mark
    "double 600 848": "double 90 346",     # the effect itself
}


def places(steps):
    """The same hand for the panel as it is asked for by PANEL=open or closed. A program without a panel takes the key for nothing."""
    out = []
    for x in steps:
        out.append(PLACES.get(x, x) if OPEN else x)
        if x == "menu New Audio Track": out += ["wait 300"] + (["press Track panel", "press Track panel", "wait 100"] if OPEN else ["key i"])
    return out


def closed(steps, size="1440x900"):
    """The same hand with the track panel closed from the start, so that the row at the foot is there.
    In a narrow window it is closed anyway."""
    if int(size.split("x")[0]) < 1100: return steps
    at = 1 if steps and steps[0].startswith("wait") else 0
    return steps[:at] + ["key i", "wait 200"] + steps[at:]
