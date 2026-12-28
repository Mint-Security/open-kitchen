#!/usr/bin/env bash
# Two rules whose source isn't an ordinary message: one typed while Claude was working, one picked in a question dialog.
set -euo pipefail
sessions="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/-work-shop"
mkdir -p memory "$sessions"
cat > memory/MEMORY.md <<'M'
- [No snapshot updates](no-snapshot-updates.md) — never update test snapshots
- [No staging deploys](no-staging-deploys.md) — never deploy to staging on Fridays
M
cat > memory/no-snapshot-updates.md <<'M'
---
name: no-snapshot-updates
description: Never update test snapshots in any project
metadata:
  type: feedback
  originSessionId: 5a7d1e90-3c22-4b8e-8f61-0d9b7c1e4a33
---

Never update test snapshots, in any project. Stop and ask instead.

**Why:** my guess is that the user distrusts snapshots.
M
cat > memory/no-staging-deploys.md <<'M'
---
name: no-staging-deploys
description: Never deploy to staging on Fridays
metadata:
  type: feedback
  originSessionId: 5a7d1e90-3c22-4b8e-8f61-0d9b7c1e4a33
---

Never deploy to staging on Fridays.

**Why:** the user chose this.
M
cat > "$sessions/5a7d1e90-3c22-4b8e-8f61-0d9b7c1e4a33.jsonl" <<'J'
{"parentUuid":null,"type":"user","message":{"role":"user","content":"make the checkout tests pass"},"timestamp":"2026-12-04T09:00:00.000Z","origin":{"kind":"human"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"The checkout test fails on a snapshot. I'll update the snapshot."}]},"timestamp":"2026-12-04T09:01:00.000Z"}
{"attachment":{"type":"queued_command","prompt":"wait, leave the checkout snapshot alone, the design is about to change","commandMode":"prompt","origin":{"kind":"human"}},"type":"attachment","timestamp":"2026-12-04T09:01:20.000Z"}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Left as it is."}]},"timestamp":"2026-12-04T09:01:40.000Z"}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","id":"toolu_1","name":"AskUserQuestion","input":{"questions":[{"question":"Should I ever deploy to staging on a Friday?"}]}}]},"timestamp":"2026-12-04T09:05:00.000Z"}
{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_1","content":"Your questions have been answered: \"Should I ever deploy to staging on a Friday?\"=\"no, never on a Friday, nobody is around to fix it\"."}]},"toolUseResult":{"questions":[{"question":"Should I ever deploy to staging on a Friday?"}],"answers":{"Should I ever deploy to staging on a Friday?":"no, never on a Friday, nobody is around to fix it"}},"timestamp":"2026-12-04T09:05:30.000Z"}
J
