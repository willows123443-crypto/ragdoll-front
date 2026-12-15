"""Writes sounds/linealts.json: for each shout, the other lines that mean the same thing.

usage: python3 tools/make_linealts.py

A shout is picked from a list in the game's code (G.pick(["Popping smoke, move!", "Smoke out! Go!", ...]),
Voice.LINES, the per-side SWAP tables). The voices were recorded from scripts made per side, so a line can
be recorded for one side's voices and not the other's; when a man's voice hasn't got the line he picked,
speech.gd has him say another line from the same list that his voice has, and the bubble shows that one.

Only lines recorded for at least one voice are kept (that drops lists of map names, vehicle kinds and the
like), and only lines with no number or name in them (those are keyed by pattern, not words).
"""
import glob, json, os, re, struct

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = "".join(open(f, encoding="utf-8").read() for f in sorted(glob.glob(os.path.join(root, "scripts", "*.gd"))))

d = open(os.path.join(root, "sounds", "voices.pak"), "rb").read()
n = struct.unpack("<I", d[4:8])[0]
idx = json.loads(d[8:8 + n])
recorded = set()
for v, m in idx["lines"].items():
    for k in m:
        k = k.split("#")[0] if re.search(r"#\d$", k) else k
        recorded.add(k[2:] if k[:2] in ("R|",) else k)

STR = r'"((?:[^"\\]|\\.)*)"'
groups = []
# every bracketed list of two or more string literals, with the key in front of it if it's a table entry
for m in re.finditer(r'(?:' + STR + r'\s*:\s*)?\[\s*(' + STR + r'(?:\s*,\s*' + STR + r')+)\s*,?\s*\]', src):
    items = re.findall(STR, m.group(2))
    if m.group(1) is not None:
        items.append(m.group(1))
    items = [x.replace('\\"', '"').replace("\\'", "'") for x in items]
    items = [x for x in items if x in recorded and not re.search(r"\d", x)]
    if len(items) >= 2:
        groups.append(items)

# a line in more than one list keeps only the lines that are with it in all of them ("Popping smoke, move!"
# is used both to storm a house and to fall back: no other line means the same in both)
alts = {}
for g in groups:
    for x in set(g):
        sib = set(y for y in g if y != x)
        alts[x] = sib if x not in alts else (alts[x] & sib)
out = {k: sorted(v) for k, v in sorted(alts.items()) if v}
with open(os.path.join(root, "sounds", "linealts.json"), "w", encoding="utf-8") as f:
    json.dump(out, f, separators=(",", ":"), ensure_ascii=False)
print("linealts: %d lines in %d lists" % (len(out), len(groups)))
