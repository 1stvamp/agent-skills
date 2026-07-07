#!/usr/bin/env python3
"""Render markdown files as styled, self-contained HTML and open them in a browser.

Usage:
    render_md.py FILE [FILE...]          render, print output paths
    render_md.py --open FILE [FILE...]   render and open in the default browser
    render_md.py --open FILE.html        open an already-rendered file (no conversion)

Outputs go to /tmp/render-md/ (override with --out-dir). Output names are
stable per source path, so re-rendering the same doc overwrites in place.

Conversion uses python-markdown. If it isn't importable, it is pip-installed
into ~/.cache/render-markdown/libs (kept out of site-packages on purpose).
If pip fails, pandoc is tried. Exit code 3 means neither converter is
available.
"""

import argparse
import hashlib
import html
import os
import platform
import re
import shutil
import subprocess
import sys
from pathlib import Path

LIB_DIR = Path.home() / ".cache" / "render-markdown" / "libs"
DEFAULT_OUT_DIR = Path("/tmp/render-md")

CSS = """
:root {
  --bg: #ffffff; --fg: #1f2328; --muted: #59636e; --border: #d1d9e0;
  --code-bg: #f6f8fa; --link: #0969da; --quote: #59636e;
}
@media (prefers-color-scheme: dark) {
  :root {
    --bg: #0d1117; --fg: #e6edf3; --muted: #9198a1; --border: #3d444d;
    --code-bg: #161b22; --link: #4493f8; --quote: #9198a1;
  }
}
* { box-sizing: border-box; }
body {
  margin: 0; padding: 2rem 1.5rem 4rem; background: var(--bg); color: var(--fg);
  font: 18px/1.6 -apple-system, BlinkMacSystemFont, "Segoe UI", "Noto Sans",
    Helvetica, Arial, sans-serif;
}
main { max-width: 46rem; margin: 0 auto; }
h1, h2, h3, h4, h5, h6 { line-height: 1.25; margin: 1.6em 0 0.6em; font-weight: 650; }
h1 { font-size: 2em; border-bottom: 1px solid var(--border); padding-bottom: 0.3em; margin-top: 0.4em; }
h2 { font-size: 1.5em; border-bottom: 1px solid var(--border); padding-bottom: 0.3em; }
h3 { font-size: 1.25em; }
a { color: var(--link); text-decoration: none; }
a:hover { text-decoration: underline; }
p, ul, ol, table, blockquote, pre { margin: 0 0 1em; }
li + li { margin-top: 0.25em; }
code, pre {
  font-family: ui-monospace, SFMono-Regular, "SF Mono", Menlo, Consolas,
    "Liberation Mono", monospace;
  font-size: 85%;
}
code { background: var(--code-bg); padding: 0.2em 0.4em; border-radius: 6px; }
pre {
  background: var(--code-bg); padding: 1em; border-radius: 6px;
  overflow-x: auto; line-height: 1.45;
}
pre code { background: none; padding: 0; font-size: 100%; }
blockquote {
  border-left: 0.25em solid var(--border); color: var(--quote);
  padding: 0 1em; margin-left: 0;
}
table { border-collapse: collapse; display: block; overflow-x: auto; }
th, td { border: 1px solid var(--border); padding: 6px 13px; }
th { font-weight: 650; }
tr:nth-child(2n) td { background: var(--code-bg); }
img { max-width: 100%; }
hr { border: 0; border-top: 1px solid var(--border); margin: 2em 0; }
li.task-list-item { list-style-type: none; }
li.task-list-item input[type="checkbox"] { margin: 0 0.4em 0.2em -1.4em; vertical-align: middle; }
.admonition {
  border: 1px solid var(--border); border-left-width: 0.25em;
  border-radius: 6px; padding: 0.5em 1em; margin-bottom: 1em;
}
.admonition-title { font-weight: 650; margin-bottom: 0.3em; }
footer.render-md-meta {
  max-width: 46rem; margin: 3em auto 0; color: var(--muted);
  font-size: 0.8em; border-top: 1px solid var(--border); padding-top: 0.8em;
}
"""

TEMPLATE = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<style>
{css}
{pygments_css}
</style>
</head>
<body>
<main>
{body}
</main>
<footer class="render-md-meta">Rendered from <code>{source}</code></footer>
</body>
</html>
"""


def pygments_css():
    try:
        from pygments.formatters import HtmlFormatter
    except ImportError:
        return ""
    light = HtmlFormatter(style="default").get_style_defs(".codehilite")
    try:
        dark = HtmlFormatter(style="github-dark").get_style_defs(".codehilite")
    except Exception:
        dark = HtmlFormatter(style="monokai").get_style_defs(".codehilite")
    return f"{light}\n@media (prefers-color-scheme: dark) {{\n{dark}\n}}"


def pip_install(*packages):
    result = subprocess.run(
        [sys.executable, "-m", "pip", "install", "--quiet",
         "--target", str(LIB_DIR)] + list(packages),
        capture_output=True, text=True)
    if result.returncode != 0:
        print(f"render_md: pip install {' '.join(packages)} failed: "
              f"{result.stderr.strip()}", file=sys.stderr)
    return result.returncode == 0


def ensure_markdown():
    """Import python-markdown (plus pymdown-extensions for GFM behaviour:
    fences in lists, task-list checkboxes, strikethrough), installing into
    LIB_DIR if needed."""
    if LIB_DIR.is_dir():
        sys.path.insert(0, str(LIB_DIR))
    try:
        import markdown
    except ImportError:
        print(f"render_md: python-markdown not found, installing to {LIB_DIR}",
              file=sys.stderr)
        if not pip_install("markdown", "pymdown-extensions"):
            return None
        sys.path.insert(0, str(LIB_DIR))
        try:
            import markdown
        except ImportError:
            return None
    try:
        import pymdownx  # noqa: F401
    except ImportError:
        print(f"render_md: installing pymdown-extensions to {LIB_DIR}",
              file=sys.stderr)
        if pip_install("pymdown-extensions"):
            sys.path.insert(0, str(LIB_DIR))
    return markdown


def build_extensions():
    exts = ["tables", "footnotes", "def_list", "attr_list", "abbr",
            "toc", "sane_lists", "admonition"]
    configs = {}
    try:
        import pymdownx  # noqa: F401
        exts += ["pymdownx.superfences", "pymdownx.tasklist", "pymdownx.tilde"]
        configs["pymdownx.tasklist"] = {"custom_checkbox": False}
    except ImportError:
        # degraded GFM: no fences-in-lists, no checkboxes, no strikethrough
        exts.append("fenced_code")
    try:
        import pygments  # noqa: F401
        exts.append("codehilite")
        configs["codehilite"] = {"guess_lang": False}
    except ImportError:
        pass
    return exts, configs


def title_for(text, path):
    match = re.search(r"^#\s+(.+)$", text, re.MULTILINE)
    if match:
        return match.group(1).strip().strip("#").strip()
    return path.stem


def out_path_for(src, out_dir):
    digest = hashlib.sha1(str(src).encode()).hexdigest()[:6]
    return out_dir / f"{src.stem}-{digest}.html"


def convert_with_markdown(markdown_mod, text):
    extensions, configs = build_extensions()
    return markdown_mod.markdown(text, extensions=extensions,
                                 extension_configs=configs)


def convert_with_pandoc(text):
    result = subprocess.run(
        ["pandoc", "-f", "gfm", "-t", "html"],
        input=text, capture_output=True, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"pandoc failed: {result.stderr.strip()}")
    return result.stdout


def render(src, out_dir, markdown_mod):
    text = src.read_text(encoding="utf-8")
    if markdown_mod is not None:
        body = convert_with_markdown(markdown_mod, text)
    else:
        body = convert_with_pandoc(text)
    page = TEMPLATE.format(
        title=html.escape(title_for(text, src)),
        css=CSS,
        pygments_css=pygments_css(),
        body=body,
        source=html.escape(str(src)),
    )
    out = out_path_for(src, out_dir)
    out.write_text(page, encoding="utf-8")
    return out


def open_in_browser(path):
    path = str(path)
    if sys.platform == "darwin":
        cmd = ["open", path]
    elif os.name == "nt":
        os.startfile(path)  # noqa  (Windows only)
        return
    elif "microsoft" in platform.release().lower() and shutil.which("wslview"):
        cmd = ["wslview", path]
    else:
        cmd = ["xdg-open", path]
    subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    parser = argparse.ArgumentParser(
        description="Render markdown to styled HTML and open in a browser.")
    parser.add_argument("files", nargs="+", type=Path,
                        help=".md files to render, or .html files to open")
    parser.add_argument("--open", action="store_true", dest="open_after",
                        help="open the result(s) in the default browser")
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    args = parser.parse_args()

    for f in args.files:
        if not f.is_file():
            parser.error(f"no such file: {f}")

    to_convert = [f.resolve() for f in args.files
                  if f.suffix.lower() not in (".html", ".htm")]
    to_open = [f.resolve() for f in args.files
               if f.suffix.lower() in (".html", ".htm")]

    markdown_mod = None
    if to_convert:
        args.out_dir.mkdir(parents=True, exist_ok=True)
        markdown_mod = ensure_markdown()
        if markdown_mod is None and shutil.which("pandoc") is None:
            print("render_md: no converter available. Install one of:\n"
                  "  pip install markdown\n  (or) apt/brew install pandoc",
                  file=sys.stderr)
            sys.exit(3)

    outputs = []
    for src in to_convert:
        out = render(src, args.out_dir, markdown_mod)
        outputs.append(out)
        print(out)

    for path in outputs + to_open if args.open_after else []:
        open_in_browser(path)
    if to_open and not args.open_after:
        # .html inputs with no --open: opening is the only thing they're for
        for path in to_open:
            open_in_browser(path)


if __name__ == "__main__":
    main()
