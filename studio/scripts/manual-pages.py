#!/usr/bin/env python3
"""The manual as pages a browser shows: manual-pages.py FROM TO [NAME [SAYS]], SAYS a sentence for the first page. Knows what manual uses: headings, paragraphs, lists, tables, pictures, links, bold and code."""
import html, os, re, shutil, sys

LOOK = """body{max-width:44rem;margin:3rem auto;padding:0 1.5rem;font:16px/1.55 -apple-system,sans-serif;color:#1a1a1f;background:#f2ede1}
h1{font-size:1.9rem}h2{font-size:1.2rem;margin-top:2.2rem}img{max-width:100%;border-radius:8px}td,th{text-align:left;padding:.35rem 1.2rem .35rem 0;border-bottom:1px solid #d9d0bf;vertical-align:top}
code{font:14px ui-monospace,monospace;background:#e6dfd0;padding:.1em .3em;border-radius:4px}pre code{display:block;padding:.8rem}a{color:inherit}
@media(prefers-color-scheme:dark){body{color:#f2ede1;background:#24211b}code{background:#3a362e}td,th{border-color:#4a453b}}"""


def words(t):
    t = html.escape(t, quote=False)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    t = re.sub(r"\*\*([^*]+)\*\*", r"<b>\1</b>", t)
    t = re.sub(r"!\[([^]]*)\]\(([^)]+)\)", r'<img src="\2" alt="\1">', t)
    return re.sub(r"\[([^]]+)\]\(([^)]+?)(\.md)?\)", lambda m: f'<a href="{m[2]}{".html" if m[3] else ""}">{m[1]}</a>', t)


def page(text):
    out, block, kind = [], [], None

    def close():
        nonlocal block, kind
        if kind == "p": out.append(f"<p>{words(' '.join(block))}</p>")
        elif kind in ("ul", "ol"): out.append(f"<{kind}>" + "".join(f"<li>{words(q)}</li>" for q in block) + f"</{kind}>")
        elif kind == "table":
            rows = [[c.strip() for c in q.strip("|").split("|")] for q in block if not re.fullmatch(r"[|\s:-]+", q)]
            out.append("<table>" + "".join("<tr>" + "".join(f"<{'th' if i == 0 else 'td'}>{words(c)}</{'th' if i == 0 else 'td'}>" for c in r) + "</tr>" for i, r in enumerate(rows)) + "</table>")
        elif kind in ("code", "line"): out.append("<pre><code>" + html.escape("\n".join(block)) + "</code></pre>")
        block, kind = [], None

    for line in text.splitlines():
        if line.startswith("```"):
            was = kind; close()
            if was != "code": kind = "code"
            continue
        if kind == "code": block.append(line); continue
        # A command to type stands four places in.
        if line.startswith("    ") and kind in (None, "line"): kind = "line"; block.append(line[4:]); continue
        head = re.match(r"(#+) (.*)", line); item = re.match(r"(- |\d+\. )(.*)", line)
        new = None if not line.strip() else "head" if head else "ul" if item and item[1] == "- " else "ol" if item else "table" if line.startswith("|") else "p"
        # A line that goes on under an item belongs to it.
        if new == "p" and kind in ("ul", "ol") and line.startswith("  "): block[-1] += " " + line.strip(); continue
        if new != kind: close()
        if head: out.append(f"<h{len(head[1])}>{words(head[2])}</h{len(head[1])}>"); continue
        kind = new
        if new: block.append(item[2] if item else line.strip())
    close()
    return "\n".join(out)


# The files keep their form's name, and so do the first programs of all.
SAID = re.compile(r"(?<!early )(?<!first )\bPHYZOME(?!\w|\.\w| files?\b)")


def main(src, to, name="PHYZOME", says=""):
    called = name
    os.makedirs(to)
    pages = []
    for name in sorted(os.listdir(src)):
        path = os.path.join(src, name)
        if name.endswith(".md"):
            text = SAID.sub(called, open(path, encoding="utf-8").read())
            title = re.search(r"^# (.+)$", text, re.M)[1]
            pages.append((name[:-3] + ".html", title))
            with open(os.path.join(to, name[:-3] + ".html"), "w", encoding="utf-8") as f:
                f.write(f'<!doctype html><meta charset="utf-8"><title>{html.escape(title)}</title><style>{LOOK}</style>\n{page(text)}\n')
        elif name.endswith(".png"): shutil.copyfile(path, os.path.join(to, name))
    # The first page is the one that lists the others, if there is one.
    pages.sort(key=lambda p: (p[0] not in ("index.html", "README.html"), p[1].lower()))
    # Help has one item, for the page that leads to all of them.
    if pages[0][0] not in ("index.html", "README.html"):
        with open(os.path.join(to, "index.html"), "w", encoding="utf-8") as f:
            f.write(f'<!doctype html><meta charset="utf-8"><title>{called} Help</title><style>{LOOK}</style>\n<h1>{called} Help</h1>\n' + (f"<p>{html.escape(says)}</p>\n" if says else "") + "<ul>" + "".join(f'<li><a href="{a}">{html.escape(b)}</a></li>' for a, b in pages) + "</ul>\n")
        pages.insert(0, ("index.html", f"{called} Help"))
    with open(os.path.join(to, "pages.txt"), "w", encoding="utf-8") as f: f.write("{}\t{}\n".format(*pages[0]))


main(*sys.argv[1:5])
