# agent-skills

Skills for Claude Code: reusable instruction packs the agent loads when a task
matches, each one a directory with a `SKILL.md` plus any bundled scripts and
reference docs.

## Skills

### render-markdown

Renders markdown docs as styled, self-contained HTML pages in /tmp and opens
them in your default browser. Say render-md or show-md with a path, or just
"show me that report" for a doc the agent has just written.

Conversion is GitHub-flavoured (tables, fenced code inside lists, task-list
checkboxes, strikethrough) and done by a bundled script, so the output is
identical every run. Also ships a `render-md` wrapper so you can call it from
the terminal via the claude CLI (or with `-o`/`--offline` to skip the agent
and just render and open).

### serena-onboard

Sets up the [Serena](https://github.com/oraios/serena) MCP server in a repo
that isn't using it yet, then onboards the codebase into a persistent
symbol-level memory store.

Use it when you land in an unfamiliar or large codebase and want the agent
navigating by symbols instead of grep. Handles the full install, restart,
onboard, verify lifecycle (an MCP server only loads on a fresh session, so
install and use can't happen in the same one).

### serena-refresh

Re-syncs Serena's project memories after the code has moved on, e.g. after a
merge, refactor or rename.

The refresh is git-scoped: only memories whose subject actually changed get
rewritten, never a blanket re-onboard. For repos already set up with Serena;
use serena-onboard for first-time setup.

### terminal-capture

Records terminal workflows with [asciinema](https://asciinema.org) and shares
them as `.cast` files or GIFs, e.g. for a README, PR description or Slack.

The GIF conversion is verified before sharing: sample frames are exported and
checked visually, so you don't ship a recording that plays back at the wrong
speed.

### wezterm-project-tab

Opens a new WezTerm tab in a project dir, names the tab, and starts Claude
Code there (or resumes the last session with `--continue`), with Remote
Control on and Serena's system prompt override.

Projects resolve by path, by name under `~/projects/trigger` or `~/projects`,
or via zoxide. The WezTerm CLI finds the running GUI without being inside it,
so you can kick a tab off from a Remote Control session on your phone and then
pick the new session up from the Claude app.

## Installing

Copy a skill directory into `~/.claude/skills/` (or a project's
`.claude/skills/`) and Claude Code picks it up on the next session.

## Licence

Apache 2.0, see [LICENSE](LICENSE).
