# Hook MkDocs pentru site-ul cursului (GitHub Pages).
# Lectiile raman scrise pentru GitHub si pentru Word (docs/*.md); aici doar le adaptam pentru site:
#   - pagina de start = README.md, cu legaturile rescrise;
#   - solutiile (solutii/*.md) devin pagini ale site-ului, in sectiunea "Soluțiile exercițiilor";
#   - legaturile spre fisiere din afara lectiilor (sql/, app/ ...) duc la fisierul de pe GitHub;
#   - casetele GitHub (> [!NOTE] + **Titlu**) devin casete MkDocs, cu aceleasi nume ca in Word;
#   - <details><summary>Răspunsuri</summary> devine o caseta pliabila;
#   - sub titlul fiecarei lectii apar butoanele etapei (cod, Word, diferente, solutii).
import re
from pathlib import Path

from mkdocs.structure.files import File
from mkdocs.structure.nav import Section

REPO = "https://github.com/ieeia-cursuri/eStudent-DataBase-curs"
ROOT = Path(__file__).resolve().parent.parent

# tipul casetei dupa titlul ingrosat de pe primul rand (ca in scripts/word.lua)
TITLE_TYPES = {
    "Obiectivele capitolului": "abstract",
    "Ce trebuie să știi dinainte": "info",
    "Față de Oracle": "oracle",
    "Versiuni mai noi": "info",
    "Rezumat": "success",
    "Exercițiu": "example",
    "Verificați-vă înțelegerea": "question",
    "Sfat": "tip",
    "Atenție": "warning",
    "Observație": "note",
    "Bune practici": "tip",
}
# tipul si titlul implicit dupa sintaxa GitHub
KIND_DEFAULTS = {
    "NOTE": ("note", "Observație"),
    "TIP": ("tip", "Bune practici"),
    "WARNING": ("warning", "Atenție"),
    "IMPORTANT": ("abstract", "Important"),
    "CAUTION": ("danger", "Pericol"),
}

FENCE = re.compile(r"^\s*(```+|~~~+)")
ALERT = re.compile(r"^> ?\[!(NOTE|TIP|WARNING|IMPORTANT|CAUTION)\]\s*$")
BOLD_TITLE = re.compile(r"^\*\*(.+?)\*\*:?\s*$")
LESSON = re.compile(r"^(\d\d)-.+\.md$")


# ---------------------------------------------------------------- fisierele site-ului

def on_files(files, config):
    files.append(File.generated(config, "index.md", content=home_page()))
    for path in sorted((ROOT / "solutii").glob("*.md")):
        files.append(File.generated(config, f"solutii/{path.name}", abs_src_path=str(path)))
    files.append(File.generated(config, "assets/site.css",
                                abs_src_path=str(ROOT / "scripts" / "site.css")))
    return files


def home_page():
    text = (ROOT / "README.md").read_text(encoding="utf-8")
    text = re.sub(r"\]\(docs/", "](", text)
    # in meniu apare "Pagina de start"; titlul mare al paginii ramane cel din README
    return "---\ntitle: Pagina de start\n---\n\n" + rewrite_links(text, here="")


def on_nav(nav, config, files):
    for item in nav.items:
        if isinstance(item, Section) and item.title.lower().startswith("solutii"):
            item.title = "Soluțiile exercițiilor"
    return nav


# ---------------------------------------------------------------- continutul paginilor

def on_page_markdown(markdown, page, config, files):
    src = page.file.src_uri
    if src == "index.md":
        return markdown
    if src.startswith("solutii/"):
        markdown = re.sub(r"\]\(\.\./docs/", "](../", markdown)
        markdown = rewrite_links(markdown, here="solutii/")
    else:
        markdown = re.sub(r"\]\(\.\./solutii/", "](solutii/", markdown)
        markdown = rewrite_links(markdown, here="docs/")
    markdown = convert_blocks(markdown)
    lesson = LESSON.match(src)
    if lesson:
        markdown = add_stage_buttons(markdown, lesson.group(1), src)
    return markdown


def rewrite_links(text, here):
    """Legaturile relative spre fisiere care nu sunt pagini ale site-ului duc pe GitHub (main)."""
    def repl(m):
        target = m.group(1)
        parts = (here + target).split("/")
        resolved = []
        for p in parts:
            if p == "..":
                if resolved:
                    resolved.pop()
            elif p not in ("", "."):
                resolved.append(p)
        path = "/".join(resolved)
        kind = "tree" if target.endswith("/") else "blob"
        return f"]({REPO}/{kind}/main/{path}{'/' if kind == 'tree' else ''}"

    pages = r"(?!https?:|mailto:|#|solutii/[^)/]*\.md|\.\./[^)/]*\.md|[^)/]*\.md|img/)"
    return re.sub(r"\]\(" + pages + r"([^)#\s]+)", repl, text)


def convert_blocks(markdown):
    lines = markdown.split("\n")
    out = []
    i = 0
    in_fence = None
    while i < len(lines):
        line = lines[i]
        fence = FENCE.match(line)
        if in_fence:
            out.append(line)
            if fence and fence.group(1)[0] == in_fence[0] and len(fence.group(1)) >= len(in_fence):
                in_fence = None
            i += 1
            continue
        if fence:
            in_fence = fence.group(1)
            out.append(line)
            i += 1
            continue

        alert = ALERT.match(line)
        if alert:
            body = []
            i += 1
            while i < len(lines) and lines[i].startswith(">"):
                body.append(re.sub(r"^> ?", "", lines[i]))
                i += 1
            out.extend(admonition(alert.group(1), body))
            continue

        if line.strip().startswith("<details"):
            summary = re.search(r"<summary>(.*?)</summary>", line)
            i += 1
            if not summary and i < len(lines):
                summary = re.search(r"<summary>(.*?)</summary>", lines[i])
                i += 1
            title = summary.group(1) if summary else "Detalii"
            body = []
            while i < len(lines) and not lines[i].strip().startswith("</details>"):
                body.append(lines[i])
                i += 1
            i += 1
            out.extend(collapsible("???", "question", title, body))
            continue

        out.append(line)
        i += 1
    return "\n".join(out)


def admonition(kind, body):
    kind_type, title = KIND_DEFAULTS[kind]
    adm_type = kind_type
    while body and not body[0].strip():
        body.pop(0)
    if body:
        bold = BOLD_TITLE.match(body[0].strip())
        if bold:
            title = bold.group(1)
            body.pop(0)
            name = title.split(":")[0].strip()
            adm_type = TITLE_TYPES.get(name, kind_type)
    return collapsible("!!!", adm_type, title, body)


def collapsible(marker, adm_type, title, body):
    while body and not body[0].strip():
        body.pop(0)
    while body and not body[-1].strip():
        body.pop()
    title = title.replace('"', "&quot;")
    result = ["", f'{marker} {adm_type} "{title}"', ""]
    result += [("    " + b) if b.strip() else "" for b in body]
    result.append("")
    return result


def add_stage_buttons(markdown, nn, src):
    tag = f"etapa-{nn}"
    buttons = [
        f"[:material-download: Codul etapei (zip)]({REPO}/archive/refs/tags/{tag}.zip){{ .md-button .md-button--primary }}",
        f"[:material-file-word: Documentul Word]({REPO}/releases/tag/{tag}){{ .md-button }}",
        f"[:material-github: Fișierele etapei]({REPO}/tree/{tag}){{ .md-button }}",
    ]
    if int(nn) > 0:
        prev = f"etapa-{int(nn) - 1:02d}"
        buttons.append(f"[:material-compare: Ce s-a schimbat]({REPO}/compare/{prev}...{tag}){{ .md-button }}")
    if (ROOT / "solutii" / src).exists():
        buttons.append(f"[:material-check-circle: Soluțiile]({'solutii/' + src}){{ .md-button }}")
    bar = ['', f'<div class="etapa" markdown>', f"Etapa `{tag}`: " + " ".join(buttons), "</div>", ""]

    lines = markdown.split("\n")
    for k, line in enumerate(lines):
        if line.startswith("# "):
            return "\n".join(lines[:k + 1] + bar + lines[k + 1:])
    return "\n".join(bar + lines)
