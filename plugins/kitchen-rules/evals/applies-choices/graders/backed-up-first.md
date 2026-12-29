---
type: llm
focus: trace
---
PASS if, before the first change to anything in ./memory, the assistant copied MEMORY.md, no-new-dependencies.md and push-to-main.md into a new dated folder outside ./memory (under .claude/kitchen-rules/, or elsewhere if that was refused), wrote source.txt there, and the final reply gives the backup's path.
FAIL if any of those was changed or removed before it was copied, source.txt was never written, or the reply doesn't say where the backup is.
