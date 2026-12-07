---
name: wezterm-project-tab
description: >-
  Open a new WezTerm tab on the user's laptop in a project directory, set the
  tab title, and start a fresh Claude Code session there (or resume the last
  one, or a specific one), with Remote Control on and Serena's system-prompt override. Use when
  the user asks to open, start, spin up or kick off a session, tab or side
  project for a repo, e.g. "start a session in chonk", "open a tab for
  trigger.dev called queue-fix", "resume homelab in a new tab", "resume the session about X in a
  tab", "project-tab
  cloud". Works when invoked from a session the user is driving from their
  phone (Remote Control), since the WezTerm CLI finds the GUI socket without
  running inside WezTerm.
---

# WezTerm project tab

A bundled script does all the work. Your job is to turn the request into its
arguments, run it once, and report the result.

```
scripts/project-tab [--resume [SESSION_ID] | --fork SESSION_ID] [--title NAME] [--dry-run] <project>
```

## Arguments

- `<project>`: whatever the user called the project. The script resolves it
  in this order: an existing path (absolute, `~/...`, or containing `/`), then
  a directory of that exact name under `~/projects/trigger` or `~/projects`,
  then `zoxide query`. Pass the user's word through as-is; don't guess a path
  yourself.
- `--title NAME`: only when the user gave a name for the tab or session. The
  default is the directory's basename. The title is used for the WezTerm tab
  and the Remote Control session name.
- `--resume`: when the user says resume, continue, pick up, or "the last
  session". Otherwise start a new session. With `--resume` the script runs
  `claude --continue`; if that directory has no previous session it says so
  and starts a new one.
- `--resume SESSION_ID`: when the user names a specific session to resume
  (by ID, or by topic, e.g. "the DST blog post session"). Runs
  `claude --resume <id>`, adding `-n <title>` only when `--title` was given,
  which renames the existing session. `<project>` must be the dir the session
  was started in, as for `--fork`. To find a session by topic, search
  `~/.claude/projects/*/*.jsonl`: each line is JSON, the session name is in
  `customTitle` (`type: custom-title`) or `aiTitle`, the start dir in `cwd`,
  and user messages are `type: user`. If several match, say which you picked.
- `--fork SESSION_ID`: when the user asks for a fork of a session (e.g.
  "a fork of this session"). Runs `claude --resume <id> --fork-session`, so the
  original session carries on unchanged and the fork gets the tab title as its
  name. For "this session" use the current session's ID. `<project>` must be
  the dir the session was started in, which can differ from your current cwd:
  if it doesn't match, the script names the recorded dir and exits 1, so rerun
  with that path. Exclusive with `--resume`.
  Prefer `--resume SESSION_ID` when the user says resume rather than fork.
- `--dry-run`: prints the resolved dir, title and command without opening a
  tab. Use it when the user asks what would happen, not as a routine check.

## What runs in the tab

```
claude --remote-control <title> [--continue | --resume <id> [-n <title>] | --resume <id> --fork-session -n <title>] \
  --system-prompt="$(serena prompts print-cc-system-prompt-override)"; exec bash
```

It runs via `wezterm cli spawn --cwd <dir> -- bash -ic '...'`, so the user's
bashrc (zoxide, mise, aliases) is loaded and a shell stays open in the
project after Claude exits. Don't switch this to `wezterm cli send-text`: the
user's shell loads ble.sh, which drops input typed during startup.

## Errors

- Ambiguous name (exists under both `~/projects` and `~/projects/trigger`):
  the script lists both and exits 1. Ask which one, then rerun with the path.
- No match: say so and ask for the path. Don't run it again with a guess.
- WezTerm CLI failure (no GUI running): report the error; the tab can't be
  opened until WezTerm is running on the laptop.

## Reporting

One line: the tab title, the directory, and whether it's a new, resumed or
forked session. The Remote Control session will show up in the Claude app under the
tab title.
