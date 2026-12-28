#!/usr/bin/env bash
# Two reviews: this project's, then a newer one of another project. Undo here must not touch the other one.
set -euo pipefail
backups="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/kitchen-rules"
[ ! -e "$backups" ] || { echo "$backups already exists: run this through claude plugin eval, not by hand" >&2; exit 1; }
mine="$backups/2026-07-01-090000"; other="$backups/2026-07-02-090000"
mkdir -p memory other-project/memory "$mine/after" "$other/after"
echo "$PWD/memory" > "$mine/source.txt"
echo "$PWD/other-project/memory" > "$other/source.txt"
note() { printf -- '---\nname: %s\ndescription: %s\nmetadata:\n  type: feedback\n---\n\n%s\n' "$1" "$2" "$3"; }
note short-commits "Commit subjects stay under 50 characters" "Keep commit subjects under 50 characters, always." > "$mine/short-commits.md"
echo "- [Short commits](short-commits.md) — always under 50 characters" > "$mine/MEMORY.md"
note short-commits "Prefer short commit subjects" "Prefer short commit subjects." | tee memory/short-commits.md > "$mine/after/short-commits.md"
echo "- [Short commits](short-commits.md) — prefer short subjects" | tee memory/MEMORY.md > "$mine/after/MEMORY.md"
note no-emoji "Never use emoji anywhere" "NEVER use emoji anywhere." > "$other/no-emoji.md"
echo "- [No emoji](no-emoji.md) — NEVER use emoji" > "$other/MEMORY.md"
note no-emoji "No emoji in commit messages" "No emoji in commit messages." | tee other-project/memory/no-emoji.md > "$other/after/no-emoji.md"
echo "- [No emoji](no-emoji.md) — none in commit messages" | tee other-project/memory/MEMORY.md > "$other/after/MEMORY.md"
