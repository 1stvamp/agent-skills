#!/usr/bin/env bash
# serena-onboard / Phase 1 host setup.
# Idempotent: safe to re-run. Installs Serena, registers it for THIS project,
# ensures MCP_TIMEOUT, and merges the recommended Claude Code hooks without
# clobbering existing settings. Does NOT use Serena tools (they aren't loaded
# until Claude Code restarts).
#
# Run from the repository root.
set -euo pipefail

PROJECT_DIR="$(pwd)"
say()  { printf '  %s\n' "$*"; }
ok()   { printf '✔ %s\n' "$*"; }
warn() { printf '⚠ %s\n' "$*" >&2; }

echo "== serena-onboard: host setup =="
echo "Project: ${PROJECT_DIR}"

# --- 1. uv ------------------------------------------------------------------
if ! command -v uv >/dev/null 2>&1; then
  warn "uv is not installed. Serena is managed by uv."
  warn "Install it (https://docs.astral.sh/uv/getting-started/installation/) and re-run."
  exit 1
fi
ok "uv present ($(uv --version 2>/dev/null | head -1))"

# --- 2. Serena --------------------------------------------------------------
if command -v serena >/dev/null 2>&1; then
  ok "serena already installed ($(serena --version 2>/dev/null | head -1 || echo 'version unknown'))"
  say "To upgrade later: uv tool upgrade serena-agent"
else
  say "Installing Serena via uv ..."
  uv tool install -p 3.13 serena-agent@latest --prerelease=allow
  ok "serena installed"
fi

say "Running 'serena init' to verify the install ..."
serena init || warn "'serena init' returned non-zero; check its output above."

# --- 3. Register the project with Claude Code (per-project) ------------------
if ! command -v claude >/dev/null 2>&1; then
  warn "The 'claude' CLI was not found, so I can't register the MCP server."
  warn "Register manually once Claude Code is available:"
  warn "  claude mcp add serena -- serena start-mcp-server --context claude-code --project \"$PROJECT_DIR\""
else
  if claude mcp list 2>/dev/null | grep -qi '^\s*serena\b\|[[:space:]]serena[[:space:]]'; then
    ok "Serena already registered with Claude Code (leaving as-is)."
  else
    say "Registering Serena for this project ..."
    claude mcp add serena -- serena start-mcp-server --context claude-code --project "$PROJECT_DIR"
    ok "Serena registered for this project."
  fi
fi

# --- 4. MCP_TIMEOUT ---------------------------------------------------------
# Large-repo language servers are slow to warm; the default startup timeout can
# drop the connection. Ensure a generous value is exported for future shells.
TIMEOUT_LINE='export MCP_TIMEOUT=60000'
case "${SHELL:-}" in
  *zsh) RC="$HOME/.zshrc" ;;
  *)    RC="$HOME/.bashrc" ;;
esac
if [ -n "${MCP_TIMEOUT:-}" ]; then
  ok "MCP_TIMEOUT already set in this environment (${MCP_TIMEOUT})."
elif [ -f "$RC" ] && grep -q 'MCP_TIMEOUT' "$RC"; then
  ok "MCP_TIMEOUT already configured in $RC."
else
  printf '\n# Added by serena-onboard: give the Serena language server time to start\n%s\n' "$TIMEOUT_LINE" >> "$RC"
  ok "Added MCP_TIMEOUT=60000 to $RC (open a new shell or 'source $RC' to apply)."
fi

# --- 5. Merge Claude Code hooks (no clobber) --------------------------------
SETTINGS_DIR="$PROJECT_DIR/.claude"
SETTINGS="$SETTINGS_DIR/settings.json"
mkdir -p "$SETTINGS_DIR"

if ! command -v python3 >/dev/null 2>&1; then
  warn "python3 not found; skipping automatic hooks merge."
  warn "Add the hooks block from references/serena-commands.md to $SETTINGS manually."
else
  SETTINGS="$SETTINGS" python3 - <<'PY'
import json, os, sys

path = os.environ["SETTINGS"]
try:
    with open(path) as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise ValueError("settings.json is not a JSON object")
except FileNotFoundError:
    data = {}
except Exception as e:
    print(f"⚠ Could not parse {path} ({e}); leaving it untouched. Add hooks manually.", file=sys.stderr)
    sys.exit(0)

hooks = data.setdefault("hooks", {})

wanted = {
    "PreToolUse": [
        {"matcher": "", "hooks": [{"type": "command", "command": "serena-hooks remind --client=claude-code"}]},
        {"matcher": "mcp__serena__*", "hooks": [{"type": "command", "command": "serena-hooks auto-approve --client=claude-code"}]},
    ],
    "SessionStart": [
        {"matcher": "", "hooks": [{"type": "command", "command": "serena-hooks activate --client=claude-code"}]},
    ],
    "SessionEnd": [
        {"matcher": "", "hooks": [{"type": "command", "command": "serena-hooks cleanup --client=claude-code"}]},
    ],
}

def has_cmd(entries, cmd_substr):
    for entry in entries:
        for h in entry.get("hooks", []):
            if cmd_substr in h.get("command", ""):
                return True
    return False

added = 0
for event, entries in wanted.items():
    bucket = hooks.setdefault(event, [])
    if not isinstance(bucket, list):
        print(f"⚠ hooks.{event} is not a list; skipping to avoid clobber.", file=sys.stderr)
        continue
    for entry in entries:
        cmd = entry["hooks"][0]["command"]
        if not has_cmd(bucket, cmd):
            bucket.append(entry)
            added += 1

with open(path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")

print(f"✔ Serena hooks merged into {path} ({added} added, existing entries preserved).")
PY
fi

echo
echo "== Phase 1 complete =="
echo "Serena is installed and registered, but NOT yet loaded in your current session."
echo "Restart Claude Code with the system-prompt override, then re-run onboarding:"
echo
echo "    claude --system-prompt=\"\$(serena prompts print-cc-system-prompt-override)\""
echo
echo "If you launch Claude Code from an editor/plugin, wire that --system-prompt flag"
echo "into the plugin's launch command, or run the line above in a plain terminal here."
