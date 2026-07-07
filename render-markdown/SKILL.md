---
name: render-markdown
description: >-
  Render markdown files as nicely styled, self-contained HTML pages in /tmp and
  open them in the user's default browser. Use whenever the user says
  render-markdown, render-md, show-markdown, show-md, or asks to render,
  preview, view, show, or open a markdown file (a README, notes, report, plan,
  or any .md doc) in the browser, "as HTML", "styled", or "prettified". Also
  use when the user asks to see or be shown a markdown document the agent just
  wrote, e.g. "show me that report" or "open the plan you just made" — if no
  file is named, render the markdown the agent created or edited most recently
  in this session.
---

# Render Markdown

Convert one or more markdown docs to styled, self-contained HTML in
`/tmp/render-md/` and open them in the default browser. A bundled script does
the conversion so output is consistent across runs; your job is picking the
right files, a quick sanity check of the output, and opening it.

## 1. Pick the files

- Paths named by the user win, always.
- No file named: use the markdown file(s) you created or edited most recently
  in this session. This is the common case ("show me what you just wrote").
- No file named and none touched this session: ask which file. Don't guess by
  rendering whatever README is lying around; opening the wrong doc in the
  user's browser is worse than a one-line question.

## 2. Render

```bash
python3 <skill-dir>/scripts/render_md.py FILE [FILE...]
```

Prints one output path per input. Notes:

- First run may auto-install python-markdown and pymdown-extensions into
  `~/.cache/render-markdown/libs` (stderr says so). This is expected. The
  pymdownx extensions give GitHub-flavoured behaviour: fenced code inside
  list items, `- [ ]` task lists as real checkboxes, `~~strikethrough~~`.
- Exit code 3 means neither python-markdown nor pandoc is available and the
  auto-install failed; install one (`pip install markdown`) and rerun.
- Output paths are stable per source file, so re-rendering overwrites in
  place and an already-open browser tab can just be refreshed.

## 3. Fast review

Read the head and a slice of the body of the generated HTML. You're checking
that conversion actually worked, not proofreading: the `<title>` is sensible,
headings became `<h1>`/`<h2>` elements, and no raw markdown leaked through
(literal `##` or ``` fences visible in body text usually mean unusual syntax
in the source). If something is broken, fix the source markdown or tell the
user; don't hand-write replacement HTML, because the whole point is
repeatable output.

Skip this step when re-rendering a file you already reviewed this session.

## 4. Open

```bash
python3 <skill-dir>/scripts/render_md.py --open FILE.md
```

`--open` renders and opens in one go (use it directly on a re-render, or once
you trust the output). The script picks the right opener per platform:
`xdg-open` on Linux, `open` on macOS, `os.startfile` on Windows, `wslview`
under WSL. Passing an already-rendered `.html` path just opens it without
converting anything.

Afterwards, tell the user the `/tmp/render-md/...` path(s) so they can reopen
or share the file later.

## Terminal wrapper

`scripts/render-md` is a bash wrapper so the user can do `render-md doc.md`
from a shell: it resolves the file path(s) and calls `claude -p` with this
skill and the needed tools allowed. With `-o`/`--offline` it skips the claude
CLI entirely and runs the bundled render script directly (render and open,
nothing else). It gets installed as `~/bin/render-md`. You normally don't
need it from inside a session; it exists for the terminal.
