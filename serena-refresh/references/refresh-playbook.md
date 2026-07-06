# Refresh playbook

Detailed guidance for the judgement calls in a Serena memory refresh. The goal is
always: change the minimum set of memories needed to make the orientation layer
accurate again.

## Mapping changed paths to memories

The script gives you changed top-level areas and a keyword shortlist. Translate
those to memories like this:

- Changes under a **module/package/service directory** → the `architecture/structure`
  memory (if the set of modules changed) and any subsystem-specific memory for
  that area.
- Changes to the **core runtime flow** (entry points, the state machine, the
  dispatch/queue/scheduler, the request or job lifecycle) → `architecture/execution_path`.
  This memory drifts the most and is worth checking on almost every refresh.
- Changes to **manifests / lockfiles / language or framework versions** →
  `tech_stack`, and `commands` if build/test/run invocations changed.
- Changes to **build config, CI, scripts, test setup** → `commands` and
  `task_completion`.
- Changes to the repo's own agent guidance (`CLAUDE.md`, `AGENTS.md`, cursor/cline
  rules) → `conventions` (re-fold them; still never edit those tracked files).

A memory not implicated by any changed path should be left exactly as it is.

## Verify before rewriting

The keyword shortlist matches on directory names and can both over- and
under-suggest. Always confirm against current code with symbol tools before
editing:

1. `get_symbols_overview` on the changed file(s) to see the new shape.
2. `find_symbol` (with body) on the key function the memory describes, to see if
   its behaviour/delegation actually changed.
3. `find_referencing_symbols` to confirm callers/relationships the memory claims.

If the code still matches the memory, do nothing. Only rewrite on a real
discrepancy.

## Tricky cases

- **Large refactor touching everything**: the diff is huge and the shortlist is
  most of the memory set. Don't blanket-rewrite. Re-derive `execution_path` and
  `structure` carefully from current symbols, update `tech_stack`/`commands` if
  needed, and treat the rest individually. If the project has genuinely turned
  over, say so and suggest a fresh onboarding pass instead.
- **Renames/moves** (`R` status, or `D`+`A` pairs): grep the memories for the old
  name/path and update every occurrence. A half-renamed memory is its own trap.
- **Deletions** (`D` status): if a memory's subject is gone, fix the memory to
  reflect the new reality or `delete_memory` it. Never leave a memory pointing at
  removed code.
- **New subsystem**: add a focused memory named for it (e.g.
  `architecture/<subsystem>`), and add a one-line pointer from `core` and
  `structure` so it's discoverable. Don't bloat `core` with its details.
- **Working-tree-only changes** (uncommitted): the script compares commits, so
  uncommitted work won't show. If the user is mid-change and wants those
  reflected, either commit first or inspect the working tree directly with symbol
  tools for the specific files they name.
- **Branch divergence**: if HEAD is on a feature branch far from the onboarding
  baseline, scope against the merge-base with main
  (`bash scripts/refresh_scope.sh "$(git merge-base main HEAD)"`) so you refresh
  for this branch's actual changes, not unrelated main history.

## Report format

Close with a short, scannable summary:

- Compared: `<baseline short-sha> .. <HEAD short-sha>`
- Updated: list each memory changed, one line on why.
- Added / removed: any new or deleted memories.
- Left unchanged (and why): the memories you checked but deliberately kept.
- Marker advanced to `<HEAD short-sha>`.

The "left unchanged" line matters: it lets the user verify your scoping was
deliberate, not an oversight.
