#!/usr/bin/env python3
"""The atlas: which folders an app keeps that do not bear its inner name. Made from the public list of Homebrew (homebrew-cask, BSD 2-Clause).
make-atlas.py <cask.json> [out.tsv]       the list: https://formulae.brew.sh/api/cask.json
Writes Sources/ChinniCore/Origin/AtlasText.swift, or a table for a look with a second argument."""
import json, re, sys, collections, os, datetime
inner = re.compile(r'(?:[A-Z0-9]{10}\.)?((?:[a-z][a-z0-9-]*)(?:\.[a-z0-9_-]+)+)$', re.I)
ends = re.compile(r'(\.(plist|savedState|binarycookies|sfl\*?\d?|ShipIt|LSSharedFileList|helper|Helper))+$')
madeBySystem = ("Preferences", "Saved Application State", "HTTPStorages", "Caches", "Containers", "WebKit", "Cookies", "Application Scripts", "Application Support")
hosts = {"com.github", "io.github", "com.gitlab", "com.electron", "org.chromium", "com.apple"}
def strings(x):
    if isinstance(x, str): return [x]
    if isinstance(x, list): return [s for y in x for s in strings(y)]
    return []
rows = []
for c in json.load(open(sys.argv[1])):
    names, ids, zap = [], set(), []
    for a in c["artifacts"]:
        for k, v in a.items():
            if k == "app":
                for x in v:
                    x = x if isinstance(x, str) else x.get("target", "")
                    if x.endswith(".app"): names.append(x.rsplit("/", 1)[-1][:-4])
            if k in ("zap", "uninstall"):
                for d in v:
                    for kk, vv in d.items():
                        if kk in ("quit",): ids |= {s.lower() for s in strings(vv) if inner.match(s)}
                        if k == "zap" and kk in ("trash", "delete"): zap += strings(vv)
    if not names or not zap: continue
    places = set()
    for z in zap:
        if not z.startswith("~/"): continue
        p = z[2:].rstrip("/"); parts = p.split("/"); last = parts[-1]; bare = ends.sub("", last.rstrip("*").rstrip("."))
        if len(parts) > 2 and parts[0] == "Library" and parts[1] in madeBySystem and len(parts) == 3 or "sharedfilelist" in p:
            m = inner.match(bare)
            if m and not m.group(1).lower().startswith("com.apple."):
                i = m.group(1).lower()
                if parts[1] in ("Preferences", "Saved Application State", "HTTPStorages") or "sharedfilelist" in p: ids.add(i)
                continue
        if "com.apple." in p or "CrashReporter" in p or "DiagnosticReports" in p or "ByHost" in p: continue
        if parts[0] == "Library":
            if len(parts) < 2 or parts[1] in ("Containers", "Group Containers", "Application Scripts", "LaunchAgents", "Mobile Documents", "Cookies", "WebKit", "HTTPStorages", "Saved Application State") or len(parts) == 2 and parts[1] in madeBySystem + ("Logs",): continue
        elif not parts[0].startswith(".") or p in (".config", ".cache", ".local", ".local/share"): continue
        if "*" in p[:-1] or p.endswith("*") and len(last) < 5: continue
        places.add(p)
    ids = {i for i in ids if not i.startswith("com.apple.")}
    # The shortest ones speak for their helpers too.
    ids = {i for i in ids if not any(i != j and i.startswith(j + ".") for j in ids)}
    if ids: rows.append([names, ids, places, c["token"]])
# A name in the list of one app that is another app's own, or a kit's that many are built with, names no app here.
word = lambda r: r[0][0].lower().split()[0]
seen = collections.defaultdict(set)
for r in rows:
    for i in r[1]: seen[i].add(word(r))
plain = lambda x: re.sub("[^a-z0-9]", "", x.lower())
def bears(i, r): return any(len(plain(n)) > 3 and (plain(n) in plain(i) or len(plain(i.split(".")[-1])) > 3 and plain(i.split(".")[-1]) in plain(n)) for n in r[0])
theirs = collections.defaultdict(set)
for r in rows:
    for i in r[1]:
        if bears(i, r): theirs[i].add(word(r))
# Named in several lists: it is the app's whose name it bears.
def keeps(i, r): return len(seen[i]) == 1 or theirs[i] == {word(r)}
rows = [[r[0], {i for i in r[1] if keeps(i, r)}, r[2], r[3]] for r in rows]
# Several editions of one app under one inner name are one entry.
by = {}
for n, ids, p, t in rows:
    if not ids: continue
    k = tuple(sorted(ids)); o = by.setdefault(k, [[], set()]); o[0] += [x for x in n if x not in o[0]]; o[1] |= p
lines = ["\t".join([",".join(k), "|".join(n), "|".join(sorted(p, key=str.lower))]) for k, (n, p) in sorted(by.items())]
if len(sys.argv) > 2: open(sys.argv[2], "w").write("\n".join(lines) + "\n")
else:
    out, quotes = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../Sources/ChinniCore/Origin/AtlasText.swift"), '"' * 3
    with open(out, "w") as f:
        f.write("\n".join([f"// Made by scripts/make-atlas.py on {datetime.date.today()}. Do not edit by hand.",
            "// From homebrew-cask, https://github.com/Homebrew/homebrew-cask, under the BSD 2-Clause License (docs/licenses/homebrew-cask.txt).",
            "enum AtlasText {", "    /// Inner names, names of the app, folders from the home folder on.", "    static let all = #" + quotes, *lines, quotes + "#", "}", ""]))
print(len(lines), "apps,", sum(len(p) for _, p in by.values()), "places")
