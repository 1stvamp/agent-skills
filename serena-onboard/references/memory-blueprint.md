# Memory blueprint (Phase 2)

The goal is a small, linked graph of memories the agent reloads every session —
not one giant note. Each memory is short and scannable. Generalise the contents
to whatever stack the repo actually uses (detect from manifests; trust the code
over config when they disagree).

## The set of memories to write

Root the graph at `core` and link outward.

- **`core`** — one-screen orientation: what the project is, the top-level layout,
  the handful of project-wide invariants that matter, and links to every other
  memory. This is the first thing future sessions read.
- **`architecture/structure`** — the module/package/service map. For a monorepo,
  the workspace tiers and what each package is for; for a service, the major
  components and how they relate. Name the real directories.
- **`architecture/execution_path`** — trace the primary runtime flow end to end:
  where a request/job/run enters, the state machine or pipeline it goes through,
  and where the actual work happens versus where it's merely orchestrated. This
  is usually the single most valuable memory.
- **`tech_stack`** — languages, frameworks, runtime, datastores, package manager,
  notable version pins.
- **`commands`** — how to build, run, test (incl. a single test), lint, and
  typecheck. Capture any non-obvious rule about *which* command proves
  correctness (e.g. "typecheck, not build, for these dirs").
- **`conventions`** — folded from the repo's own agent guidance (see below):
  naming, error handling, API/data patterns, anything the maintainers call out.
- **`task_completion`** — what "done" means here: required checks before a change
  is considered correct, changeset/release rules, files that must move together.
- **`tool_quirks`** — Serena tool parameter/behaviour quirks observed in this
  build, so future sessions don't retry failed calls (these differ across Serena
  versions).

Add repo-specific memories beyond these whenever a subsystem is worth its own
note. Encourage writing a new memory the moment a fresh area is understood — the
store should compound over a working session.

## Fold in, never clobber

Before writing memories, read the repo's existing agent guidance and capture its
substance rather than reinventing it:

- `CLAUDE.md` (root **and** any subdirectory copies)
- `AGENTS.md`
- `.cursorrules` and `.cursor/rules/`
- `.github/copilot-instructions.md`
- `.clinerules`
- `README.md` / `CONTRIBUTING.md` for build/test/release specifics

These are tracked project files encoding decisions the team already made. Write
their content into Serena memories; **do not edit them**. Only `.serena/` (the
untracked memory layer) should change.

## Verification recipe (symbol tools only)

The acceptance test for onboarding is answering a real structural question using
**only** `get_symbols_overview`, `find_symbol`, and `find_referencing_symbols` —
no grep, no full-file reads. A good question is "where does <the core unit of
work> actually get executed, and what calls into <the central component>?"

Typical flow:
1. `get_symbols_overview` on the suspected entry-point file(s).
2. `find_symbol` (with body) on the key function to confirm what it delegates to.
3. `find_referencing_symbols` on that function to find its real callers.

If the answer comes together without grep, the language server is warm and the
agent is routing through Serena. If you reach for grep, stop: either the LSP
isn't warm yet (give it time / re-query) or the tool-bias workarounds aren't
active (re-launch with the system-prompt override). Report which tools you used
so the user can see the routing worked.
