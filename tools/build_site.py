"""Renders codelab/codelab.md into a codelab-style website at docs/index.html.

    python tools/build_site.py

Each "## " heading becomes a step; a "Duration: N" line under it sets its minutes.
Admonitions use python-markdown syntax:  !!! done "Done when"
"""

import html
import re
from pathlib import Path

import markdown

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "codelab" / "codelab.md"
OUT = ROOT / "docs" / "index.html"


def parse(text: str) -> tuple[dict, list[dict]]:
    meta = {}
    m = re.match(r"---\n(.*?)\n---\n", text, re.S)
    if m:
        for line in m.group(1).splitlines():
            key, _, value = line.partition(":")
            meta[key.strip()] = value.strip()
        text = text[m.end() :]
    steps = []
    for chunk in re.split(r"^## ", text, flags=re.M)[1:]:
        title, _, body = chunk.partition("\n")
        minutes = 0
        d = re.match(r"\s*Duration:\s*(\d+)\s*\n", body)
        if d:
            minutes = int(d.group(1))
            body = body[d.end() :]
        steps.append({"title": title.strip(), "minutes": minutes, "body": body})
    return meta, steps


def render(body: str) -> str:
    out = markdown.markdown(body, extensions=["fenced_code", "tables", "admonition", "sane_lists", "attr_list"])
    out = out.replace("<table>", '<div class="table"><table>').replace("</table>", "</table></div>")
    return re.sub(r'<a href="(https?://[^"]+)"', r'<a href="\1" target="_blank" rel="noopener"', out)


def main() -> None:
    meta, steps = parse(SRC.read_text())
    total = sum(s["minutes"] for s in steps)
    nav, sections = [], []
    for i, s in enumerate(steps, 1):
        mins = f'<span class="mins">{s["minutes"]} min</span>' if s["minutes"] else ""
        nav.append(
            f'<li><a href="#step-{i}" data-step="{i}"><span class="num">{i}</span>'
            f'<span class="label">{html.escape(s["title"])}</span>{mins}</a></li>'
        )
        sections.append(
            f'<section class="step" id="s{i}" data-minutes="{s["minutes"]}" hidden>'
            f'<p class="kicker">Step {i} of {len(steps)}</p><h2>{html.escape(s["title"])}</h2>'
            f"{render(s['body'])}</section>"
        )

    title = html.escape(meta.get("title", "Codelab"))
    page = TEMPLATE.format(
        title=title,
        summary=html.escape(meta.get("summary", "")),
        author=html.escape(meta.get("author", "")),
        repo=html.escape(meta.get("repo", "#")),
        total=total,
        count=len(steps),
        nav="\n".join(nav),
        sections="\n".join(sections),
    )
    OUT.write_text(page)
    print(f"Wrote {OUT.relative_to(ROOT)}: {len(steps)} steps, {total} minutes")


TEMPLATE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{summary}">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Google+Sans+Flex:wght@400;500;700&family=Roboto+Mono:wght@300;400;500&display=swap" rel="stylesheet">
<link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/styles/github.min.css">
<link rel="stylesheet" href="assets/style.css">
</head>
<body>
<header class="top">
  <button class="menu" aria-label="Show steps" aria-expanded="false">☰</button>
  <div class="brand"><span class="glyph">{{ }}</span><span>{title}</span></div>
  <a class="gh" href="{repo}" target="_blank" rel="noopener">View on GitHub</a>
  <div class="progress"><span></span></div>
</header>
<div class="layout">
  <nav class="steps" aria-label="Steps">
    <p class="meta">{count} steps · about {total} min</p>
    <ol>
{nav}
    </ol>
    <p class="by">{author}</p>
  </nav>
  <main>
    <article>
{sections}
    </article>
    <footer class="pager">
      <button class="prev">← Back</button>
      <span class="left"></span>
      <button class="next">Next →</button>
    </footer>
  </main>
</div>
<script src="https://cdnjs.cloudflare.com/ajax/libs/highlight.js/11.9.0/highlight.min.js"></script>
<script src="assets/app.js"></script>
</body>
</html>
"""

if __name__ == "__main__":
    main()
