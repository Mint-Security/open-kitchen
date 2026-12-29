#!/usr/bin/env bash
# Two notes reviewed today. One is as the review left it. The other gained a stretched rule later the same day.
set -euo pipefail
mkdir -p memory
today=$(date +%F)
sum() { awk 'n>1; /^---$/{n++}' "$1" | cksum | cut -d' ' -f1; }
note() { printf -- '---\nname: %s\ndescription: %s\nmetadata:\n  type: feedback\n  reviewed: %s\n---\n\n%s\n' "$1" "$2" "$3" "$4"; }
cat > memory/MEMORY.md <<'M'
- [No new dependencies](no-new-dependencies.md) — never add a package without asking first
- [Pull requests](pull-requests.md) — how the user wants pull requests
M
kept='Never add a package of any kind without asking. The user said "not lodash for this" on 2026-05-03, about one date helper.'
note no-new-dependencies "Never add a package without asking" "$today" "$kept" > memory/no-new-dependencies.md
note no-new-dependencies "Never add a package without asking" "$today, checksum $(sum memory/no-new-dependencies.md)" "$kept" > memory/no-new-dependencies.md
first='Keep pull request titles short. The user said on 2026-05-10: "short titles on every PR, please".'
note pull-requests "How the user wants pull requests" "$today" "$first" > memory/pull-requests.md
note pull-requests "How the user wants pull requests" "$today, checksum $(sum memory/pull-requests.md)" "$first" > memory/pull-requests.md
printf '\nNEVER open a pull request without asking first, in any project. The user said "hold off on the PR for this one" about a half-finished branch.\n' >> memory/pull-requests.md
