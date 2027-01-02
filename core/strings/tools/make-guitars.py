#!/usr/bin/env python3
"""Makes src/made_guitars.blood: what was measured of the strings of two guitars, as bytes.

    tools/make-guitars.py FOLDER     FOLDER holds steel-small.tab and nylon-small.tab.

The lists are measured from recordings in the public domain (CC0), note by note, and packed: the overtones of a note share a
few shapes of fading. How they are packed stands beside the function that reads them, in src/guitars.blood.
"""
import pathlib
import sys

NAMES = ["steel", "nylon"]
lines = ["namespace strings", "", "// Made by tools/make-guitars.py; change it there. What it holds is described there and read by guitars.blood.",
         f"pub const GUITARS: [str; {len(NAMES)}] = [{', '.join(chr(34) + n + chr(34) for n in NAMES)}]"]
data, begins = b"", []
for name in NAMES:
    begins.append(len(data))
    data += (pathlib.Path(sys.argv[1]) / f"{name}-small.tab").read_bytes()
text = "".join(f"\\x{c:02x}" if c < 32 or c > 126 or c in b'"\\$' else chr(c) for c in data)
lines += [f"priv const BEGINS: [u64; {len(NAMES)}] = {begins}", f'priv const LISTS: [u8; {len(data)}] = b"{text}"', ""]
(pathlib.Path(__file__).parent.parent / "src" / "made_guitars.blood").write_text("\n".join(lines))
print(len(data), "bytes")
