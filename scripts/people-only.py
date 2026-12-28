#!/usr/bin/env python3
"""Commit va pull request matnida faqat odam turadi, AI vositasi emas (CLAUDE.md, "Qoidalar").

install      git ilgaklarini shu nusxaga qoʻyadi (hamma worktree uchun bitta)
commit-msg F ilgak: yozilayotgan commitning matni va muallifi
pre-push R   ilgak: yuborilayotgan yangi commitlar
pr           GitHub: pull requestning commitlari, sarlavhasi va matni
claude       Claude Code: commit yoki pull request buyrugʻining matni (.claude/settings.json)
"""
import json, os, re, subprocess, sys

# Commit yozadigan odamlar, git'dagi ismi bilan. Yangi odam kelsa, shu yerga qoʻshiladi.
PEOPLE = ["AlbatrosPromotions"]
# Saytdagi "Merge" tugmasi commitni shu nomdan yozadi. Muallif boʻla olmaydi.
BUTTON = "GitHub"

AI = r"(?:claude|anthropic|chat ?gpt|gpt|openai|codex|gemini|copilot|cursor|devin|aider|windsurf|an? ai)\b"
VERB = "generated|created|written|coded|made|built|assisted|authored"
BY = re.compile(r"\b((?:co-?authored|pair-programmed|signed-off|reviewed|helped|" + VERB + r")-by):[ \t]*([^<\n\r\"'\\]*)", re.I)
MADE = re.compile(r"\b(?:" + VERB + r") (?:with|by|using) \W{0,3}" + AI, re.I)
LINK = re.compile(r"https?://(?:claude\.ai/(?:code|chat|share)|chatgpt\.com|chat\.openai\.com|gemini\.google\.com)[^\s)\"'\\]*", re.I)

# Matn yozadigan buyruqlar. Oʻqiydigani (git log, git merge-base, gh api GET) tekshirilmaydi.
WRITES = re.compile(r"\bgit\s+(?:-\S+\s+\S+\s+)*(?:commit|merge)(?![\w-])|\bgh pr (?:create|edit|merge|comment|review)\b"
                    r"|\bgh api\b[^|;&]*\s(?:-X|--method|-f|-F|--field|--raw-field|--input)\b")


def credit(text):
    """Matndagi AI imzolari."""
    found = [f"{m[1]}: {m[2].strip()}" for m in BY.finditer(text) if m[2].strip() not in PEOPLE]
    return found + [m[0] for m in MADE.finditer(text)] + [m[0] for m in LINK.finditer(text)]


def git(*args):
    return subprocess.run(["git", *args], stdout=subprocess.PIPE, encoding="utf-8", errors="replace", check=True).stdout


def ident(kind):
    return git("var", f"GIT_{kind}_IDENT").split(" <")[0].strip()


def commits(*revs):
    found = []
    for record in git("log", "--format=%h%x1f%an%x1f%cn%x1f%B%x1e", *revs).split("\x1e"):
        if record.strip():
            sha, author, committer, text = record.strip().split("\x1f")
            wrong = ([f"muallif {author}"] if author not in PEOPLE else [])
            wrong += [f"yozgan {committer}"] if committer not in PEOPLE + [BUTTON] else []
            found += [f"{sha}: {w}" for w in wrong + credit(text)]
    return found


def install():
    common = os.path.abspath(git("rev-parse", "--git-common-dir").strip())
    for name in ("commit-msg", "pre-push"):
        path = os.path.join(common, "hooks", name)
        if os.path.exists(path) and "people-only.py" not in open(path).read():
            sys.exit(f"{path} band, unga tegilmadi")
        with open(path, "w") as f:
            # Eski tarmoqda skript yoʻq: asosiy papkadagisi ishlaydi.
            f.write(f"""#!/bin/sh
s="$(git rev-parse --show-toplevel)/scripts/people-only.py"
[ -f "$s" ] || s="{os.path.dirname(common)}/scripts/people-only.py"
[ -f "$s" ] || exit 0
exec python3 "$s" {name} "$@"
""")
        os.chmod(path, 0o755)


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    found = []
    if mode == "install":
        return install()
    if mode == "commit-msg":
        text = open(sys.argv[2], encoding="utf-8", errors="replace").read()
        found = [f"{k} {ident(v)}" for k, v in (("muallif", "AUTHOR"), ("yozgan", "COMMITTER")) if ident(v) not in PEOPLE]
        found += credit(re.split(r"^.*-{8} >8 -{8}.*$", text, flags=re.M)[0])
    elif mode == "pre-push":
        for line in sys.stdin:
            sha = line.split()[1]
            if set(sha) != {"0"}:
                found += commits(sha, "--not", f"--remotes={sys.argv[2]}")
    elif mode == "pr":
        pull = json.load(open(os.environ["GITHUB_EVENT_PATH"], encoding="utf-8"))["pull_request"]
        found = commits(f"{pull['base']['sha']}..{pull['head']['sha']}")
        found += [f"pull request matni: {c}" for c in credit(f"{pull['title']}\n{pull['body'] or ''}")]
    elif mode == "claude":
        call = json.loads(sys.stdin.buffer.read())
        given = call.get("tool_input", {})
        text = given.get("command") or "\n".join(v for v in given.values() if isinstance(v, str))
        if "command" not in given or WRITES.search(text):
            found = credit(text)
    else:
        sys.exit(__doc__)
    if found:
        print("Rad etildi: bu yerda faqat odam turadi, AI vositasi emas.", *dict.fromkeys(found), sep="\n  ", file=sys.stderr)
        print("Tuzatiş: imzo qatorini oling, muallif sifatida buyurgan odamni qoʻying."
              " Yangi odam boʻlsa, scripts/people-only.py dagi PEOPLE ga qoʻşing.", file=sys.stderr)
        sys.exit(2)


main()
