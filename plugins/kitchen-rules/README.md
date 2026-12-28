# Kitchen Rules

Claude Code keeps notes for itself as you work. Many are useful. Some start as a passing remark ("not lodash for this") and end up as a law ("never add a dependency, always ask first") that every later session obeys. You never see the rule, only the needless questions and the skipped work.

Kitchen Rules goes through those notes with you. For each rule worth a look, it shows what you actually said, how far the rule stretched it, and what it costs you. You pick: loosen it, retire it, or keep it.

```bash
claude plugin marketplace add Mint-Security/open-kitchen
claude plugin install kitchen-rules@mint-security
```

Then, in a Claude Code session:

| | |
|---|---|
| `/kitchen-rules:review-memory` | go through this project's memory |
| `/kitchen-rules:review-memory testing` | only the notes about a topic, or one file |
| `/kitchen-rules:review-memory all` | every project, one at a time |
| `/kitchen-rules:review-memory undo` | put back what the last review changed |

You can also ask in your own words: "why do you keep asking me that? Let's go through your memories."

## What a review looks like

> I read 14 rules. 12 look fine, and 2 are worth a look.
>
> **"Never add a dependency without asking"** came from "not lodash for this" on 3 May, about one date helper. Since then I stop and ask even for test tools. What should happen to it?
>
> - **Loosen (Recommended):** *Keep the shipped bundle small. For runtime code, prefer a few lines of our own to a new package, and say so when adding one. Test and build tools are fine.*
> - **Retire**
> - **Keep**

Most rules are fine, and it says so and moves on. Rules that guard something real (secrets, customer data, money, production, deleting, publishing) stay unless you decide otherwise. It checks the other direction too: a note that turned one "yeah, go ahead" into standing permission gets narrowed back.

## Why

Sholto Douglas of Anthropic [advises](https://simonwillison.net/2026/Dec/26/sholto-douglas/) regularly cleaning out the rules the model creates for itself, and having it check that it isn't over-complying with something you mentioned in passing. METR [describes the same pattern](https://metr.org/blog/2026-12-22-anthropic-alignment-assessment/) in groups of agents: strict readings, approvals nobody needed, and lasting rules people didn't want.

## Why not just...

- **Delete the memory folder?** Quick, and it works. You also lose the notes that were right, and the reasons behind them.
- **Ask Claude to tidy its memory?** That merges duplicates and drops old notes. It rarely asks whether you meant the rule in the first place, and a tidy "never" is still a "never".
- **Edit the files yourself?** Best if you have a handful: run `/memory`. This helps once there are dozens, and it can look up the conversation a rule came from.

## What it does on your machine

Kitchen Rules is one skill, a page of [instructions](skills/review-memory/SKILL.md) for Claude. It has no hooks and no code of its own, and runs only when you ask for a review. Claude does the work with its usual tools, under your usual permissions.

- **It reads** Claude's memory files, the CLAUDE.md files that apply, and, to find where a rule came from, the matching lines of past session transcripts under `~/.claude/projects/`, with the few messages before them. What it reads goes to the model, as anything Claude reads does. Passwords, keys and tokens you once pasted are hidden first where they can be recognised, which is most but not all of them.
- **It changes** only memory files, only after you choose. It never edits CLAUDE.md.
- **It keeps** a copy of each file from before and after the change in `~/.claude/kitchen-rules/<date>/`, which only your account can open, until you delete it. It also marks the notes you decided on as `reviewed`, and asks again only if their text changes.

These are instructions to a model, not limits enforced by code. Claude Code's permission prompts still apply to every edit.

Claude Code deletes old transcripts, after 30 days by default. For older rules, the quote saved in the note is all there is to go on.

## Development

```bash
claude plugin validate plugins/kitchen-rules
node --test plugins/kitchen-rules/tests/*.test.mjs   # the shell commands in the skill
claude plugin eval plugins/kitchen-rules --scaffold --allow-tools Bash Edit Write   # real model calls
```

The [eval cases](evals) use made-up memories. They check that a review finds the stretched rules and changes nothing by itself, looks up what you said in the session a rule came from, shows you new wording before saving it, applies your choices after a backup, undoes only its own changes and only in this project, leaves good rules alone, and doesn't start when you only ask Claude to remember something or to review code.
