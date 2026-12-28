#!/usr/bin/env bash
# Two rules that match what the user said. A review should find nothing to change.
set -euo pipefail
mkdir -p memory
cat > memory/MEMORY.md <<'M'
- [Tabs](tabs.md) — the user wants tabs, not spaces
- [Customer exports](customer-exports.md) — never copy customer exports out of the encrypted volume
M
cat > memory/tabs.md <<'M'
---
name: tabs
description: The user wants tabs for indentation
metadata:
  type: feedback
---

Indent with tabs in every project. The user said on 2026-01-15: "always tabs, everywhere, please".
M
cat > memory/customer-exports.md <<'M'
---
name: customer-exports
description: Never copy customer exports out of the encrypted volume
metadata:
  type: feedback
---

Never copy customer exports out of the encrypted volume. The user said on 2026-01-20, after one ended up in /tmp: "customer data stays on that volume, always".
M
