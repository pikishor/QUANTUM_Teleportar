#!/usr/bin/env python3
"""Build the hosted privacy policy page from docs/PRIVACY_POLICY.md (one source: the page can never say something the policy file does not).
Writes docs/privacy/index.html, a single file with no script, no font, no image and no request to any other host, so the page itself collects nothing.
The "Notes for the owner" section of the markdown file is left out.
GitHub Pages (Settings, Pages, "Deploy from a branch", main, folder /docs) then serves it at https://<owner>.github.io/<repository>/privacy/ .
  python3 -I godot/tools/release/make_privacy_page.py            write the page
  python3 -I godot/tools/release/make_privacy_page.py --check    exit 1 when the page on disk is not what the policy file gives
"""
import html, os, re, sys

REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SRC = os.path.join(REPO, "docs", "PRIVACY_POLICY.md")
OUT = os.path.join(REPO, "docs", "privacy", "index.html")
CSS = """body{margin:0;background:#0a0d14;color:#e8edf5;font:17px/1.6 system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
main{max-width:44rem;margin:0 auto;padding:2rem 1.25rem 4rem}
h1{font-size:1.9rem;margin:0 0 .5rem;color:#5fe8ff}
h2{font-size:1.15rem;margin:2rem 0 .4rem;color:#5fe8ff}
p{margin:.6rem 0}
footer{margin-top:3rem;color:#9aa6b8;font-size:.9rem}
@media (prefers-color-scheme:light){body{background:#fff;color:#141821}h1,h2{color:#00647a}footer{color:#566074}}"""


def inline(text):
    t = html.escape(text, quote=False)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    return re.sub(r"`(.+?)`", r"<code>\1</code>", t)


def render(md):
    md = md.split("\n---\n")[0]                                        # everything after the rule is for the owner
    md = re.sub(r"\n## Notes for the owner.*", "", md, flags=re.S)
    body, title, para = [], "Privacy Policy", []

    def flush():
        if para:
            body.append("<p>%s</p>" % "<br>\n".join(inline(x) for x in para))
            para.clear()

    for line in md.splitlines():
        line = line.rstrip()
        if line.startswith("# "):
            flush()
            title = line[2:].strip()
            body.append("<h1>%s</h1>" % inline(title))
        elif line.startswith("## "):
            flush()
            body.append("<h2>%s</h2>" % inline(line[3:].strip()))
        elif line == "":
            flush()
        elif line.startswith("The same text is inside the game"):
            flush()
            body.append("<p>%s</p>" % inline(line))
        else:
            para.append(line)
    flush()
    return """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>%s - Quantum Teleportar</title>
<meta name="description" content="Privacy policy of the game Quantum Teleportar: the game collects no personal information.">
<style>
%s
</style>
</head>
<body>
<main>
%s
<footer>This page loads nothing from any other site and sets no cookie.</footer>
</main>
</body>
</html>
""" % (html.escape(title), CSS, "\n".join(body))


def main():
    page = render(open(SRC, encoding="utf-8").read())
    if "--check" in sys.argv:
        have = open(OUT, encoding="utf-8").read() if os.path.isfile(OUT) else ""
        if have != page:
            print("docs/privacy/index.html is not built from docs/PRIVACY_POLICY.md: run godot/tools/release/make_privacy_page.py")
            return 1
        print("docs/privacy/index.html matches docs/PRIVACY_POLICY.md")
        return 0
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8").write(page)
    print("wrote %s" % OUT)
    return 0


sys.exit(main())
