# Serena commands reference

Known-good at authoring time (Serena ≈ v1.5, `claude-code` context). Serena
explicitly warns that third-party/marketplace install snippets go stale, so if a
command errors or behaves unexpectedly, fetch the current upstream docs and adapt:

- README: https://raw.githubusercontent.com/oraios/serena/refs/heads/main/README.md
- Running: https://oraios.github.io/serena/02-usage/020_running.html
- Clients (Claude Code section): https://oraios.github.io/serena/02-usage/030_clients.html
- Memories & onboarding: https://oraios.github.io/serena/02-usage/045_memories.html

## Install (one-time, host-wide)

Serena is managed by `uv`. Installing uv is the only prerequisite.

```bash
uv tool install -p 3.13 serena-agent@latest --prerelease=allow
serena init
```

After this, the `serena` command is on PATH. Upgrade later with
`uv tool upgrade serena-agent`.

## Register for Claude Code

Per-project (preferred for a single repo — scopes Serena to this project):

```bash
claude mcp add serena -- serena start-mcp-server --context claude-code --project "$(pwd)"
```

One-shot helper alternative: `serena setup claude-code`.

Global (all projects, resolves project from the working directory):

```bash
claude mcp add --scope user serena -- serena start-mcp-server --context claude-code --project-from-cwd
```

Verify with `/mcp` inside Claude Code after restarting.

## The tool-bias workarounds (important on recent Claude Code + Opus)

Built-in tool descriptions bias the agent toward its own grep/read, so Serena can
end up *connected but ignored*. Two counter-measures:

### 1. System-prompt override (apply at launch)

```bash
claude --system-prompt="$(serena prompts print-cc-system-prompt-override)"
```

If Claude Code is launched by an editor/plugin, wire this flag into the plugin's
launch command, or run the line above in a plain terminal in the repo root for a
one-off session. (Pasting the override text into a local `CLAUDE.local.md` is a
weaker fallback.)

### 2. Hooks (merge into `.claude/settings.json`, don't clobber)

The bootstrap script installs these automatically. Manual form:

```json
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "", "hooks": [{ "type": "command", "command": "serena-hooks remind --client=claude-code" }] },
      { "matcher": "mcp__serena__*", "hooks": [{ "type": "command", "command": "serena-hooks auto-approve --client=claude-code" }] }
    ],
    "SessionStart": [
      { "matcher": "", "hooks": [{ "type": "command", "command": "serena-hooks activate --client=claude-code" }] }
    ],
    "SessionEnd": [
      { "matcher": "", "hooks": [{ "type": "command", "command": "serena-hooks cleanup --client=claude-code" }] }
    ]
  }
}
```

What they do: `remind` nudges back to symbol tools after consecutive grep/read
calls; `activate` activates the project and loads Serena's instructions at session
start; `cleanup` clears hook session data; `auto-approve` auto-approves Serena
tool calls when Claude Code is already in a permissive mode. Hooks are an alpha
feature but strongly recommended for reliable tool use.

## Troubleshooting

- **`serena` not found by the client even though it's on PATH** — give the full
  path to the executable in the MCP launch command.
- **Server fails to start in time** (common on large monorepos while the language
  server indexes) — raise the startup timeout: `export MCP_TIMEOUT=60000`.
- **Tools connected but the agent keeps grepping** — the system-prompt override
  almost certainly didn't apply (typical with editor-launched CLIs); re-launch
  with it, or confirm the hooks are firing.
- **Language server needs extra env vars** (e.g. some toolchains) — add them via
  an `env` key on the `serena` MCP entry; a spawned MCP process may not inherit
  vars set only in your shell profile.
