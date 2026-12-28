# Changelog

## kitchen-rules 0.1.0

First release.

- `/kitchen-rules:review-memory` goes through the rules Claude saved for itself, traces each one worth a look to what you said, and asks whether to loosen, retire or keep it.
- Nothing changes until you choose. Files are backed up first, and `/kitchen-rules:review-memory undo` puts them back.

## commonmind 1.0.0

The first release of Commonmind: a shared, searchable history of your team's Claude Code and Codex sessions, with no server. It sits beside the plugins as a tool of its own, and installs on its own.

- Each machine publishes its transcripts into a folder, a private Syncthing carries the folder between teammates, and `search_sessions`, `list_authors` and `get_session` read it over MCP.
- A team forms through invites: `commonmind invite` prints one install-and-join command, good for 24 hours.
- `commonmind members` lists the team's devices. On the creator's machine, `commonmind remove` takes one out and cancels open invites; every teammate drops it on hearing of the removal, from the creator's machine or from a teammate who already has. It keeps what it already received.
- Transcripts are shared whole, with everyone on the team. `--exclude` or a `.commonmind-ignore` file keeps a directory and everything below it out, and a session that was held back stays held back.
- Releases are tagged `commonmind--vX.Y.Z`. The installer, and the command an invite prints, download from this repository's latest release.
- Requires macOS or Linux. Apache-2.0, like the rest of the repository.

## pair 0.1.4

- Two lines in the mod are written so the Claude directory's scan can read them: a field that shared its name with `read()`, and the call that starts the pairing's timer.
- No change in what Pair does.

## pair 0.1.3

- The guest's pane shows when the host's Claude is at work, as the host's spinner does: from the moment a turn starts until it ends, a row under the conversation says Claude is thinking, or working while a tool call runs, with how long the turn has taken (`✻ Thinking… (12s)`).
- The header names a tool only while its call runs; it used to name the last one, long after it was back. A guest on 0.1.2 sees that too.
- `/pair preview` follows a turn as it happens: it used to change only when the next row came in.
- A subagent's turns and calls no longer turn the host's working status on or off, or name its tools.

## pair 0.1.2

- In the desktop app, a guest's message box now empties once the message is sent, as it already did in the terminal; a message that isn't sent, such as one that's too long, stays in the box to fix.
- The first pairing on a machine says up front that it can take a minute or so while pair downloads Syncthing, and the status line and the Pair pane say so until the download is done.
- The host's messages in the guest's pane, and the status colors in the pane and the band, follow the theme instead of fixed colors, so they read in light mode too.

## pair 0.1.1

- A listing icon: two sprouts in one pot.
- The README says what Pair does on your machine: the programs it runs and why, the files it writes, what it sends and where, what it reads, and the one kind of prompt it submits.
- No change in what Pair does.

## pair 0.1.0

First release candidate.

- `/pair` hosts the session and puts an invite on the clipboard once its Syncthing is up: a secret code and the host's device ID. `/pair <invite>` joins it. Peer to peer over a private Syncthing the plugin downloads and checks on first use: no server, no account.
- The guest's pane draws the host's session the way Claude Code draws it, in the terminal's style or the desktop's, the conversation so far first.
- The guest sees the whole session, from where it was last compacted, as it happens, and their messages go straight to the host's Claude, at most 8 a minute.
- `/pair preview` shows the host's pane above the guest's before anyone joins.
- Everything from the other side is cleaned before it is shown.
- Requires Claude Code 2.1.291 or newer, on macOS or Linux.

## dividend 0.1.3

- The file opener's three commands (`explorer.exe`, `open -t`, `xdg-open`) are each written out at the call that runs them, so the Claude directory's scan can check them, and the token-count formatter has a clearer name.
- No change in what Dividend does.

## dividend 0.1.2

- A plan-limit tip leaves once its window resets, whether or not it was read or its kind turned off. A muted weekly tip used to stay in the pane long after its reset.
- A limit tip you have already read or muted, shown while its window is still open, now says *Earlier warning* and points to the status line for current usage, instead of sitting unexplained beside a lower figure.
- The band's *All tips* button is now *Usage & tips*, no longer dimmed, so the way into the pane says what is in it.
- While the Dividend pane is open, the same tip no longer shows above the prompt too; it comes back when the pane closes.
- In a narrow pane, instruction-file labels sit above their buttons, and the instruction files' total says *tokens*.

## dividend 0.1.1

- A session that opens on Mythos or Fable suggests Opus 5.5, while switching re-caches little. Turned off with the other limit tips, or by *Don't show these*.

## dividend 0.1.0

First public release.

- Tips above the prompt on the prompt cache, the context and plan limits, each with a short explanation and what to do about it.
- *Compact now* with a brief to carry on from, and *Ask Claude*, which drafts a request in the prompt box for the tips Claude can act on.
- `/dividend` pane: the prompt cache's warm-until time, the instruction files (each one opens), every tip, and short lessons.
- `/dividend session`, `/dividend learn`, `/dividend compact`, and `/dividend reset`, which deletes everything Dividend saved.
- Requires Claude Code 2.1.291 or newer.
