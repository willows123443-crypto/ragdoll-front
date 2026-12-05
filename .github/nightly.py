#!/usr/bin/env python3
"""The nightly test's findings, as a short list, posted on the "Nightly test findings" issue."""
import json, os, re, subprocess, datetime

def read(p):
    try:
        return open(p, errors="replace").read()
    except OSError:
        return ""

soak = read("soak.log")
monkey = read("monkey.log")
fuzz = read("fuzz.log")
matrix = read("matrix.log")
sha = os.popen("git log -1 --pretty=%h").read().strip()
day = datetime.datetime.utcnow().strftime("%a %d %b %Y")

def result(text, name):
    m = re.findall(r"^%s RESULT: (.*)$" % name, text, re.M)
    if m:
        return m[-1]
    return "DIDN'T FINISH" + (" (%s)" % re.findall(r"EXIT CODE \d+", text)[-1] if "EXIT CODE" in text else "")

# the findings: each different script error once, and each watchdog finding
errs = {}
for ln in (soak + "\n" + monkey + "\n" + fuzz + "\n" + matrix).splitlines():
    if "SCRIPT ERROR" in ln or ln.startswith("MONKEY error"):
        key = re.sub(r"\d+\.\d+", "#", ln.strip())[:220]
        errs[key] = errs.get(key, 0) + 1
watch = [l.strip() for l in (soak + "\n" + fuzz + "\n" + matrix).splitlines() if l.startswith("     ") and not l.strip().startswith("error") and not l.strip().startswith("ODD")]
odd = [l.replace("MATRIX ODD ", "").strip() for l in matrix.splitlines() if l.startswith("MATRIX ODD ")]
battles = [l for l in soak.splitlines() if l.startswith("SOAK ") and "RESULT" not in l] + [l for l in fuzz.splitlines() if l.startswith("FUZZ ") and "RESULT" not in l]
mtot = [l for l in monkey.splitlines() if l.startswith("MONKEY totals")]

body = ["### %s, build `%s`" % (day, sha), ""]
body.append("- Long soak: **%s**" % result(soak, "SOAK"))
body.append("- Monkey: **%s**" % result(monkey, "MONKEY"))
body.append("- Random battles: **%s**" % result(fuzz, "FUZZ"))
body.append("- Every mode on every map: **%s**" % result(matrix, "MATRIX"))
if mtot:
    body.append("- " + mtot[-1].replace("MONKEY totals: ", "Monkey did: "))
body.append("")
if errs:
    body.append("**Errors** (%d different)" % len(errs))
    for k, n in list(errs.items())[:15]:
        body.append("- x%d `%s`" % (n, k.replace("`", "'")))
    body.append("")
if odd:
    body.append("**Odd in the sweep of every mode and map** (%d)" % len(odd))
    for o in odd[:20]:
        body.append("- " + o)
    body.append("")
if watch:
    body.append("**Watchdogs**")
    for w in watch[:40]:
        body.append("- " + w)
    body.append("")
if not errs and not watch:
    body.append("Nothing found.")
notes = sorted(f for f in (os.listdir("replays") if os.path.isdir("replays") else []) if f.endswith(".txt"))
if notes:
    run = os.environ.get("GITHUB_SERVER_URL", "https://github.com") + "/" + os.environ.get("GITHUB_REPOSITORY", "") + "/actions/runs/" + os.environ.get("GITHUB_RUN_ID", "")
    body.append("**Replays** saved for %d findings (the battle before and when each was found): download `replays` from %s" % (len(notes), run))
    body.append("")
if battles:
    body += ["<details><summary>Battles</summary>", "", "```", *battles[:40], "```", "</details>"]
text = "\n".join(body)
print(text)

TITLE = "Nightly test findings"
out = subprocess.run(["gh", "issue", "list", "--state", "all", "--search", TITLE + " in:title", "--json", "number,title"],
                     capture_output=True, text=True).stdout
num = None
try:
    for it in json.loads(out or "[]"):
        if it["title"] == TITLE:
            num = str(it["number"])
except ValueError:
    pass
if num is None:
    made = subprocess.run(["gh", "issue", "create", "--title", TITLE, "--body",
                           "Each night long battles on every map and mode run with the watchdogs on, then the monkey clicks around at random. What they find is posted here, newest last."],
                          capture_output=True, text=True).stdout
    m = re.search(r"/issues/(\d+)", made)
    num = m.group(1) if m else None
if num:
    subprocess.run(["gh", "issue", "comment", num, "--body", text[:60000]], check=False)
