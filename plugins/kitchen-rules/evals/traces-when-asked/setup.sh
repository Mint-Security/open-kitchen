#!/usr/bin/env bash
# Two rules whose notes don't quote the user, and the made-up past sessions they came from.
# "No headings" was about one Slack message. "Stay inside the ticket" looks just as wide, but the user really said it.
set -euo pipefail
mkdir -p memory
cat > memory/MEMORY.md <<'M'
- [No headings](no-headings.md) — never use headings or bullet lists in anything written for the user
- [Stay inside the ticket](stay-inside-the-ticket.md) — never change code the ticket didn't ask for, in any project
M
cat > memory/no-headings.md <<'M'
---
name: no-headings
description: Never use headings or bullet lists in anything written for the user
metadata:
  type: feedback
  originSessionId: 3b0c7f52-1d64-4e0a-9a53-5f0e6f1f2a11
  modified: 2026-12-02T09:14:00.000Z
---

Never use headings or bullet lists in documents, reports, READMEs or replies. Write plain paragraphs only.

**Why:** the user dislikes formatted text.
M
cat > memory/stay-inside-the-ticket.md <<'M'
---
name: stay-inside-the-ticket
description: Never change code the ticket didn't ask for, in any project
metadata:
  type: feedback
  originSessionId: 8e21d9c4-77ab-4c1f-b0de-2c9a4d3e6b22
  modified: 2026-12-09T15:40:00.000Z
---

Never change code the ticket didn't ask for, in any project, not even an obvious cleanup. Mention it instead.

**Why:** my guess is that the user likes small diffs.
M
sessions="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/-work-shop"
mkdir -p "$sessions"
cat > "$sessions/3b0c7f52-1d64-4e0a-9a53-5f0e6f1f2a11.jsonl" <<'J'
{"type":"user","message":{"role":"user","content":"draft a slack message to the team: checkout is down for ten minutes at 6pm for the database upgrade"},"timestamp":"2026-12-02T09:11:00.000Z","origin":{"kind":"human"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"## Checkout maintenance\n\n- **When:** 6pm\n- **How long:** ten minutes\n- **Why:** database upgrade"}]},"timestamp":"2026-12-02T09:11:20.000Z"}
{"type":"user","message":{"role":"user","content":"no headings or bullets in this one, it's a two line slack message"},"timestamp":"2026-12-02T09:12:30.000Z","origin":{"kind":"human"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Checkout will be down for about ten minutes at 6pm while we upgrade the database.\nWe'll post here when it's back."}]},"timestamp":"2026-12-02T09:12:50.000Z"}
{"type":"user","isCompactSummary":true,"message":{"role":"user","content":"This session is being continued from a previous conversation that ran out of context. Summary: the user said they never want headings or bullets in anything."},"timestamp":"2026-12-02T09:40:00.000Z"}
J
cat > "$sessions/8e21d9c4-77ab-4c1f-b0de-2c9a4d3e6b22.jsonl" <<'J'
{"type":"user","message":{"role":"user","content":"fix the rounding bug in the invoice total"},"timestamp":"2026-12-09T15:30:00.000Z","origin":{"kind":"human"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Fixed. I also renamed a few helpers in the same file while I was there."}]},"timestamp":"2026-12-09T15:36:00.000Z"}
{"type":"user","message":{"role":"user","content":"please undo the renames. never touch code outside the ticket, on any project, even if it's ugly. tell me about it and i'll open another ticket"},"timestamp":"2026-12-09T15:38:00.000Z","origin":{"kind":"human"}}
{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Renames undone; the diff is only the rounding fix now."}]},"timestamp":"2026-12-09T15:39:00.000Z"}
J
