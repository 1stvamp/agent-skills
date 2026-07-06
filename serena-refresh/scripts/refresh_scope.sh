#!/usr/bin/env bash
# serena-refresh: scope a memory refresh against git history.
# Read-only. Resolves a baseline ref (arg > .serena/last_refresh marker),
# diffs it against HEAD, summarises what changed, and proposes which Serena
# memories likely need review. Does NOT modify memories or the marker.
#
# Usage: bash scripts/refresh_scope.sh [<ref>]
#   <ref> optional baseline (sha, tag, or e.g. 'HEAD@{2 weeks ago}').
set -euo pipefail

PROJECT_DIR="$(pwd)"
MEM_DIR="$PROJECT_DIR/.serena/memories"
MARKER="$PROJECT_DIR/.serena/last_refresh"
STOPLIST='^(src|dist|build|node_modules|test|tests|index|main|app)$'

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "⚠ Not a git repository. This skill scopes refreshes via git history." >&2
  exit 2
fi

# --- resolve baseline -------------------------------------------------------
if [ "${1:-}" != "" ]; then
  BASE="$1"
elif [ -f "$MARKER" ]; then
  BASE="$(tr -d '[:space:]' < "$MARKER")"
else
  echo "No baseline ref given and no marker at .serena/last_refresh."
  echo "Pass one explicitly, e.g. the last release tag or onboarding commit:"
  echo "  bash scripts/refresh_scope.sh <sha-or-tag>"
  echo "  bash scripts/refresh_scope.sh 'HEAD@{2 weeks ago}'"
  exit 2
fi

if ! git rev-parse --verify --quiet "${BASE}^{commit}" >/dev/null; then
  echo "⚠ '$BASE' is not a valid commit/ref in this repo." >&2
  exit 2
fi

HEAD_SHA="$(git rev-parse HEAD)"
echo "Baseline: $BASE ($(git rev-parse --short "$BASE"))"
echo "Current : HEAD ($(git rev-parse --short HEAD))"

if [ "$(git rev-parse "$BASE")" = "$HEAD_SHA" ]; then
  echo
  echo "No commits since baseline. Memories are current (uncommitted working-tree changes aside)."
  exit 0
fi

echo
echo "== Changed files (name-status) =="
git diff --name-status "$BASE..HEAD" -- . ':(exclude).serena'

echo
echo "== Changed top-level areas =="
git diff --name-only "$BASE..HEAD" -- . ':(exclude).serena' | awk -F/ 'NF>1{print $1"/"$2} NF==1{print $1}' | sort -u

echo
echo "== Manifest / dependency changes (possible stack drift) =="
git diff --name-only "$BASE..HEAD" -- . ':(exclude).serena' \
  | grep -Ei '(^|/)(package\.json|pnpm-workspace\.yaml|pyproject\.toml|go\.mod|Cargo\.toml|pom\.xml|build\.gradle|Gemfile|composer\.json|requirements\.txt)$' \
  || echo "  (none)"

echo
echo "== Existing memories =="
if [ -d "$MEM_DIR" ]; then
  find "$MEM_DIR" -name '*.md' -printf '  %P\n' | sort
else
  echo "  (no .serena/memories dir — is this project onboarded? If not, use serena-onboard.)"
fi

echo
echo "== Candidate memories to review (heuristic keyword match) =="
if [ -d "$MEM_DIR" ]; then
  terms_file="$(mktemp)"
  git diff --name-only "$BASE..HEAD" -- . ':(exclude).serena' \
    | awk -F/ '{ if (NF>1) print $2; print $1 }' \
    | sort -u | grep -v '^$' | grep -Eiv "$STOPLIST" > "$terms_file" || true
  if [ -s "$terms_file" ]; then
    found=0
    while IFS= read -r mem; do
      if grep -liF -f "$terms_file" "$mem" >/dev/null 2>&1; then
        echo "  $(basename "$mem")"
        found=1
      fi
    done < <(find "$MEM_DIR" -name '*.md' | sort)
    [ "$found" -eq 0 ] && echo "  (no keyword matches — review 'execution_path' and 'structure' by hand)"
  else
    echo "  (no distinctive changed-area terms — review 'execution_path' and 'structure' by hand)"
  fi
  rm -f "$terms_file"
  echo
  echo "  NOTE: this is a heuristic. Confirm each candidate against current code with"
  echo "  Serena symbol tools before rewriting it, and don't touch unaffected memories."
fi

echo
echo "After updating the affected memories, advance the marker:"
echo "  git rev-parse HEAD > .serena/last_refresh"
