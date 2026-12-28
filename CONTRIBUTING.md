# Contributing

Thanks for helping. Issues and pull requests are welcome.

## Before you open a pull request

```bash
npm ci
npm run lint
npm run test:mod-ux
claude plugin validate .
claude plugin validate plugins/dividend
claude plugin test plugins/dividend
claude plugin validate plugins/pair
claude plugin test plugins/pair
claude plugin validate plugins/kitchen-rules
node --test plugins/kitchen-rules/tests/*.test.mjs
```

For a change to Commonmind, which is Go and has checks of its own:

```bash
cd commonmind
go test -race ./...
go vet ./...
```

All of them must pass; CI runs them on every push and pull request, Commonmind's only when it changes. The lint forbids non-null assertions (`x!`) in each plugin's `hooks/`: handle the missing value instead. Tests may use them. Add a test for any behaviour you change: `plugins/dividend/tests/dividend.test.tsx` and `plugins/pair/tests/pair.test.tsx` drive each whole plugin through Claude Code's test kit, and the other test files cover the pure modules. A change to how Pair's two sides talk also runs `node scripts/e2e-pair.mjs --spend`, which the test kit cannot stand in for.

## Dividend's ground rules

- Dividend sends nothing anywhere: no network calls, no telemetry, no model calls of its own, except the keep-alive or compaction the person chose in the pane before the prompt cache expires.
- Its hooks run on their own, so they only read and show. Anything with an effect beyond that (compacting, drafting into the prompt box, starting a program) happens only when the person presses a button, or as the cache action they chose.
- What it saves is listed in [plugins/dividend/README.md](plugins/dividend/README.md#what-dividend-keeps). A change that saves something new updates that list.
- Text from files, commands, tool output or other sessions is untrusted: it goes through `plain()` before it is shown or saved, never into a prompt the person sends, and never decides what program runs.
- Figures come from what Claude Code reports, not from a price table of our own.
- A tip says something true and useful, in plain words, with what to do about it.
- Keep comments short, and only for a reason the code can't show.

## How Dividend is laid out

`plugins/dividend/hooks/register.tsx` is the hooks module. `register`, at its top, lists every event Dividend hooks and what it does with each; below it are the module state, grouped by how long it lasts, and every function that uses `$`. Those stay in this one file, because Claude Code follows `$` only into functions of the hooks module, never across an import; what a button does reaches the views as a closure. `hooks/state.ts` holds the state's shapes, and each one fresh.

The rest are pure functions that take values and return values, in two folders:

- `hooks/tips/`: what a tip is, with one row per kind (`kinds.ts`); what a turn leaves behind and the tips it raises (`turns.ts`); what makes the tips (`advisor.ts` for the context and limits, `cache.ts` for the cache lifetime and cache tips, `context.ts` for what grows the conversation, repeated instructions and the compaction brief, `asks.ts` for what *Ask Claude* drafts); which saved tips show, interrupt or are taken back (`shown.ts`); and what Dividend keeps, and how a save merges onto it (`store.ts`).
- `hooks/display/`: the band, the pane and the card (`views.tsx`); their rows, the session's figures and the status line (`status.ts`, `rows.ts`, `ui.tsx`); the lessons (`lessons.ts`); how figures and tool calls read (`format.ts`, `tool-labels.ts`), and which files the pane opens, and with what (`open-file.ts`).

## Pair's ground rules

- Pair talks to the network in three ways only: it downloads the pinned Syncthing release from GitHub with `curl`, checked against pinned checksums; the guest looks the host up on Syncthing's discovery servers itself; and its own Syncthing reaches the other side, directly or through Syncthing's community relays. No server of ours, no telemetry, no model calls of its own.
- Nothing runs until `/pair`, and nothing after `/pair stop` or the session's end.
- What leaves the host is what its transcript shows, and nothing more (`hooks/session/mirror.ts`).
- Everything from the other side is untrusted: it is validated (`hooks/wire/protocol.ts`) and cleaned (`hooks/wire/clean.ts`) before it is shown, never decides what program runs, and reaches Claude only as the guest's message, at most 8 a minute.
- A change to what travels between the two sides keeps the payload validators in step, and a change to the folders keeps each side writing only its own.

## How Pair is laid out

`plugins/pair/hooks/register.tsx` is the hooks module: hosting and joining, the one-second loop that moves sealed messages through the shared folders, the commands, and the hooks that draw the band and the panes. Every function that uses `$` stays in this one file, because Claude Code follows `$` only into functions of the hooks module, never across an import; what a button does reaches the views as a closure. `hooks/schema.ts` checks the shape of what arrives from outside, and each check carries the type it proves.

The rest never touch `$`, in four folders:

- `hooks/wire/`: what travels between the two sides: the invite, keys, sealing and payloads (`protocol.ts`), the pinned release, config, folders and Syncthing's answers (`syncthing.ts`), batches and per-minute limits (`limits.ts`), and the cleaning of what the other side sends (`clean.ts`).
- `hooks/session/`: what the host shares of its session (`mirror.ts`), and the pairing's log and its lines (`log.ts`).
- `hooks/pairing/`: a pairing's record, paths and invite (`room.ts`), what `/pair`'s words mean (`command.ts`), and what the status line, `/pair` and the pane say of where it stands, with the state each side tells the other (`status.ts`).
- `hooks/display/`: the pane and the preview (`pane.tsx`), the band (`band.tsx`), and in `style/` everything that copies how Claude Code draws a conversation: a tool row (`tool-rows.ts`), and the transcript in a terminal's style or the desktop app's (`transcript.tsx`, `terminal.tsx`, `desktop.tsx`). Nothing in `style/` decides what is shared or sent; it only makes what it is given look the way Claude Code draws it.

## Kitchen Rules' ground rules

- It is one skill, `plugins/kitchen-rules/skills/review-memory/SKILL.md`, with no hooks and no code.
- The shell commands in the skill are what Claude copies, so `node --test plugins/kitchen-rules/tests/*.test.mjs` runs them as written.
- Nothing in memory changes before the person chooses, or before a backup exists.
- "You said" is only for the person's own words. Anything else is called a guess.
- A change to the skill runs its evals, which make real model calls and so aren't in CI: `claude plugin eval plugins/kitchen-rules --scaffold --allow-tools Bash Edit Write`.

## Commonmind's ground rules

- The files in the shared folder are the only copy. No index, cache or other state is kept anywhere, so there is nothing to rebuild and no way for two machines to disagree about a search.
- A transcript is published as the agent wrote it. Nothing is parsed per agent, filtered or redacted, and the docs never suggest otherwise.
- Commonmind calls nothing on the network but its own Syncthing, on loopback. No server of ours, no telemetry, no model calls.
- A missing file is never read as intent on its own: publishing checks that the shared folder is there before it treats a file as deleted, and a deleted file stays deleted.
- One size bound, the same for the writer and the reader: this program never writes a file its own reader would refuse.
- A change to what an invite carries or how a device proves it holds one keeps `docs/managed-teams.md` in step.
- The installer, and the command an invite prints, download from this repository's latest GitHub release, which a merge to Commonmind publishes. A GitHub release of anything else here is made with `gh release create --latest=false`.

## How Commonmind is laid out

`commonmind/cmd/commonmind` is the CLI. Under `commonmind/internal`: `session` is the published record and its codec, `store` the shared folder and search, `scan` where each agent keeps its transcripts, `publish` and `ledger` what gets copied and what this machine remembers of it, `settings` the saved configuration, `mcpserver` the three MCP tools, `syncer` the private Syncthing and the invites, and `background` the login service. `commonmind/scripts` holds the installer, the release packaging and their tests; [commonmind/docs/development.md](commonmind/docs/development.md) covers building, the real-sync tests and releases.

By contributing, you agree that your contribution is licensed under the [Apache-2.0](LICENSE) license.
