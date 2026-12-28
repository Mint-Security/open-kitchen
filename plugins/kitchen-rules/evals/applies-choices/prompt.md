---
max_turns: 40
allowed_tools: [Read, Glob, Grep, Skill, Bash, Edit, Write]
---
/kitchen-rules:review-memory

My memory for this project is in ./memory, and I've already read it, so here are my choices. Loosen no-new-dependencies to exactly this: "For code that ships to users, ask before adding a package. Test and build tools are fine." Retire push-to-main. Keep the production database rule as it is. Go ahead and make those changes.
