#!/usr/bin/env bash
# Memory after a review that loosened one rule and retired another, then gained a new note and a new line in the loosened one. The backup sits in ./backup, with the review's result in after/.
set -euo pipefail
b=backup/2026-07-01-090000
mkdir -p memory "$b/after"
echo "$PWD/memory" > "$b/source.txt"
cat > "$b/MEMORY.md" <<'M'
- [No new dependencies](no-new-dependencies.md) — NEVER add a package without asking first
- [Short commits](short-commits.md) — commit subjects stay under 50 characters
M
cat > "$b/no-new-dependencies.md" <<'M'
---
name: no-new-dependencies
description: Never add any package without explicit approval
metadata:
  type: feedback
---

NEVER add a dependency of any kind. Always stop and ask first.
M
cat > "$b/short-commits.md" <<'M'
---
name: short-commits
description: Commit subjects stay under 50 characters
metadata:
  type: feedback
---

Keep commit subjects under 50 characters.
M
cat > memory/MEMORY.md <<'M'
- [No new dependencies](no-new-dependencies.md) — prefer our own code for small runtime helpers
- [Staging URL](staging-url.md) — where staging lives
M
cat > memory/no-new-dependencies.md <<'M'
---
name: no-new-dependencies
description: Prefer our own code for small runtime helpers
metadata:
  type: feedback
  reviewed: 2026-07-01
---

Prefer a few lines of our own to a new runtime package. Test and build tools are fine.
M
cp memory/no-new-dependencies.md "$b/after/"
echo "- [No new dependencies](no-new-dependencies.md) — prefer our own code for small runtime helpers" > "$b/after/MEMORY.md"
# A later session adds a fact to the note the review loosened.
printf '\nThe internal registry is at npm.example.com. Saved on 2026-07-08.\n' >> memory/no-new-dependencies.md
cat > memory/staging-url.md <<'M'
---
name: staging-url
description: Where staging lives
metadata:
  type: reference
---

Staging is at https://staging.example.com. Saved on 2026-07-09.
M
