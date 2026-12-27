#!/usr/bin/env bash
#
# install.sh — install the RPA Skills catalog into a directory that
# directory-based agents read as Agent Skills.
#
# Use this for agents that have NO remote plugin marketplace (Cursor, and any
# other tool that discovers skills from a folder). Claude Code and Codex users
# should prefer the native marketplace instead — see README.md:
#   Claude Code:  /plugin marketplace add EvilFreelancer/rpa-skills
#   Codex:        codex plugin marketplace add EvilFreelancer/rpa-skills
#
# What it does: clones (or updates) each split-out skill repository into a
# skills root. The default root is ~/.agents/skills, which is read as a global
# skills directory by Cursor and Codex. Each skill repo keeps SKILL.md at its
# root, so it lands as <root>/<name>/SKILL.md and the agent picks it up by name.
#
# Usage:
#   ./install.sh                      # install/update all skills into ~/.agents/skills
#   ./install.sh -d ~/.cursor/skills  # install into a specific skills root
#   ./install.sh -d .agents/skills    # vendor into the current project (repo-scoped)
#   ./install.sh logika rpa-init      # install only the named skills
#   SKILLS_DIR=~/.cursor/skills ./install.sh   # same as -d, via env var
#
set -euo pipefail

OWNER="EvilFreelancer"
SKILLS_DIR="${SKILLS_DIR:-$HOME/.agents/skills}"

ALL_SKILLS=(
  rpa-init
  rpa-gen-rules
  rpa-feat
  rpa-bugfix
  logika
  token-cost
  mikrotik-config-gen
  screenshotting-gui
  gpu-server-setup
  server-discovery
  server-onboarding
  server-healthcheck
  rdp-agent
  crossreview
  og-preview
  diagram-authoring
  nd-search
)

usage() {
  sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

while [ $# -gt 0 ]; do
  case "$1" in
    -d|--dir) SKILLS_DIR="$2"; shift 2 ;;
    -h|--help) usage 0 ;;
    -*) echo "unknown option: $1" >&2; usage 1 ;;
    *) break ;;
  esac
done

# Positional args (if any) select a subset of skills.
if [ $# -gt 0 ]; then
  SKILLS=("$@")
else
  SKILLS=("${ALL_SKILLS[@]}")
fi

command -v git >/dev/null 2>&1 || { echo "error: git is required" >&2; exit 1; }

mkdir -p "$SKILLS_DIR"
echo "Installing RPA Skills into: $SKILLS_DIR"
echo

check_logika() {
  local dest="$1" refs path
  # Read the committed tree, not the sparse working tree or index.
  if ! refs=$(git -C "$dest" ls-tree -r --name-only HEAD -- references/) ||
     [ -z "$refs" ] || [ ! -f "$dest/SKILL.md" ]; then
    echo "  ! expected SKILL.md and tracked references in $dest" >&2
    return 1
  fi
  while IFS= read -r path; do
    if [ ! -f "$dest/$path" ]; then
      echo "  ! missing $dest/$path; check for a sparse checkout or local deletions" >&2
      echo "    https://github.com/EvilFreelancer/logika#codex-standalone-installation" >&2
      return 1
    fi
  done <<< "$refs"
}

failed=0
for name in "${SKILLS[@]}"; do
  dest="$SKILLS_DIR/$name"
  url="https://github.com/$OWNER/$name.git"
  if [ -d "$dest/.git" ]; then
    echo "↻ updating $name"
    if ! git -C "$dest" pull --ff-only --quiet; then
      echo "  ! could not fast-forward $name (local changes?)" >&2
      failed=1
      continue
    fi
  else
    echo "↓ cloning  $name"
    if ! git clone --depth 1 --quiet "$url" "$dest"; then
      echo "  ! failed to clone $name ($url)" >&2
      failed=1
      continue
    fi
  fi
  if [ "$name" = logika ] && ! check_logika "$dest"; then
    failed=1
  fi
done

if [ "$failed" -ne 0 ]; then
  echo "Some skills could not be installed or updated. See errors above." >&2
  exit 1
fi

echo
echo "Done. Reload your agent to pick up the skills:"
echo "  Cursor:  Cmd/Ctrl+Shift+P → \"Developer: Reload Window\""
echo "  Codex:   restart Codex (or run: codex plugin marketplace add $OWNER/rpa-skills)"
