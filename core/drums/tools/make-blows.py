#!/usr/bin/env python3
"""Makes src/made_blows.blood: the blows of the drums, as one byte for each number (two for a pitch, and two for all of a skin:
its low tones lie so close that they nearly cancel each other, and the rest has to come out right).

    tools/make-blows.py FOLDER     needs numpy. FOLDER holds p0.txt to p11.txt, one number a line, in the order of PIECES.

The lists are measured from recordings in the public domain (CC0) and are too large to lie here as text. In each: blows,
tones, 12 moments, 24 bands of how alike the two sides are, 24 of right over left; for each blow its strength and loudness,
its tones (hz, size, seconds to -60 dB, where in its turn, what the right side hears of it: re, im) and its hiss in dB, 24
bands by 12 moments; last how long it takes to come, blows of one strength, whether each side has a hiss of its own.
How a number is packed stands beside the function that reads it, in src/blows.blood.
"""
import pathlib
import sys
import numpy as np

PIECES = ["kick", "snare", "high_tom", "mid_tom", "low_tom", "shut_hat", "half_hat", "open_hat", "foot_hat", "ride", "crash", "bell"]
# How loud each stands in the kit, dB; and all of it 6 dB down, so that hard strokes of several drums stay under the top.
STANDS = [x - 6 for x in (-7.9, -2.3, -10.1, -1.0, -1.2, -4.5, 0.0, 1.5, 0.0, 0.0, 0.0, 0.0)]
byte = lambda x: np.clip(np.round(x), 0, 255).astype(np.uint8)


def number(x, wide, turns=False):
    """In `wide` bytes, the whole part first. What counts in turns begins again at 256."""
    x = np.round(x * 256 ** (wide - 1)).astype(int)
    x = x % 256 ** wide if turns else np.clip(x, 0, 256 ** wide - 1)
    return np.column_stack([x >> 8 * (wide - 1 - k) & 255 for k in range(wide)])


db = lambda x: 20 * np.log10(np.maximum(x, 1e-12))


def blow(strength, loudness, tones, hiss, wide):
    hz, size, seconds, turn, re, im = tones.T
    ear = np.hypot(re, im)
    level = db(size)
    # What rings longest stands first: the engine leaves off the last ones once they are silent.
    last = seconds * (130 + level + np.maximum(0, db(ear)))
    order = np.argsort(-last, kind="stable")
    top = level.max()
    pitch = np.round(np.log2(hz / 20) * 6000).astype(int)
    packed = np.column_stack([pitch >> 8, pitch & 255, number((top - level) / 0.4, wide), number(np.log2(seconds / 0.003) * 20, wide),
                              number(turn * 256, wide, True), number((db(ear) + 40) / 0.4, wide), number(np.arctan2(im, re) / (2 * np.pi) * 256, wide, True)])
    power = size ** 2 * seconds * (1 + ear ** 2)
    middle = (power * np.log2(hz / 20)).sum() / power.sum()
    return middle, [strength, loudness, top], packed[order].astype(np.uint8).tobytes() + byte((16 - hiss) / 0.5).tobytes()


def main():
    heads, data = [], b""
    for p in range(len(PIECES)):
        x = np.fromfile(pathlib.Path(sys.argv[1]) / f"p{p}.txt", float, -1, " ")
        blows, n = int(x[0]), int(x[1])
        step = 2 + 6 * n + 288
        comes, takes, apart = np.append(x[62 + blows * step:], 0)[:3]
        wide = 2 if p < 5 else 1
        head = [n, blows, takes, comes, apart, STANDS[p], len(data), wide, *x[2:62]]
        middles, said = [], []
        for b in range(blows):
            of = x[62 + b * step:][:step]
            middle, of_blow, packed = blow(of[0], of[1], of[2:2 + 6 * n].reshape(n, 6), of[2 + 6 * n:], wide)
            middles.append(middle)
            said += of_blow
            data += packed
        # Where most of its sound lies, in octaves over 20 Hz: round there a harder stick changes nothing.
        head += [float(np.mean(middles)), *said]
        heads.append(head + [0] * (69 + 3 * 16 - len(head)))
    text = "".join(f"\\x{c:02x}" if c < 32 or c > 126 or c in b'"\\$' else chr(c) for c in data)
    lines = ["namespace drums", "", "// Made by tools/make-blows.py; change it there. What it holds is described there and read by blows.blood.",
             f"pub const NAMES: [str; {len(PIECES)}] = [{', '.join(chr(34) + p + chr(34) for p in PIECES)}]",
             f"priv const HEADS: [f32; {len(heads) * len(heads[0])}] = [{', '.join(f'{v:.7g}' if '.' in f'{v:.7g}' or 'e' in f'{v:.7g}' else f'{v:.7g}.0' for h in heads for v in h)}]",
             f'priv const BLOWS: [u8; {len(data)}] = b"{text}"', ""]
    (pathlib.Path(__file__).parent.parent / "src" / "made_blows.blood").write_text("\n".join(lines))
    print(len(data), "bytes")


main()
