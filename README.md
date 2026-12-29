<img src=".github/assets/open-kitchen-banner.jpg" alt="Open Kitchen">

# AI'ing better - community by Mint

Small tools for working with AI agents.

We work with AI agents all day and keep building things to make that better. We're about to publish the ones we keep using here, starting with Dividend, Pair and Commonmind - take what's useful, and tell us what's missing.

## Claude Code marketplace

| Plugin | What it's for |
|---|---|
| [Dividend](plugins/dividend) | A Claude Code [mod](https://code.claude.com/docs/en/plugins/mods/overview) that gives you tips, while you work, on your prompt cache, your context and your plan's limits |
| [Pair](plugins/pair) | A mod that shares your session with someone: they watch it live and can talk to your Claude, peer to peer with no server. A proof of concept |
| [Kitchen Rules](plugins/kitchen-rules) | A skill that goes through the rules Claude saved for itself in its memory: see what you actually said, then keep, loosen or retire each one |

```bash
claude plugin marketplace add Mint-Security/open-kitchen
claude plugin install dividend@mint-security
claude plugin install pair@mint-security
claude plugin install kitchen-rules@mint-security
```

Then start a session (or run `/reload-plugins`) and type `/dividend`, `/pair` to share the session, or `/kitchen-rules:review-memory` to go through Claude's memory. Dividend and Pair need Claude Code 2.1.291 or newer; Pair also needs macOS or Linux. In the desktop app, add `Mint-Security/open-kitchen` under Settings, Plugins, Add. To pin a release, see [SECURITY.md](SECURITY.md#updates).

Pair is a proof of concept: read its [security model](plugins/pair/README.md#security-model-poc) before you hand anyone an invite.

These plugins run inside Claude Code with your permissions, so each one's README says exactly what it does on your machine.

## Commonmind

[Commonmind](commonmind) is a shared, searchable history of your team's Claude Code and Codex sessions, with no server. Each machine copies the transcripts its agents already write into a folder, a private Syncthing carries the folder between teammates, and your agent searches it over MCP. It's a Go program for macOS and Linux that you install yourself, not a plugin.

Transcripts are shared as they are, tool output and any secret in it included, with everyone on the team. Read [what it shares](commonmind/README.md) and [what it can do](SECURITY.md#what-commonmind-can-do) before you set up a team.

## Skydive Tracker

[Skydive Tracker](tools/skydive-tracker) is a standalone Mac app for reviewing what OpenAI’s Skydive recorded on your machine. See saved summaries alongside a timeline of activity. With Accessibility enabled, you can also see which controls Skydive clicked while the viewer was running. [Try the synthetic demo](https://skydive-mint.pages.dev/) or [build it locally](tools/skydive-tracker#install-from-source).

## Desktop mod UX testing

[Mod UX Lab](tools/mod-ux/README.md) is an experimental harness that tests Claude Desktop mods with a tester agent, screen recordings, observable checks and a separate UX critic. `npm run mod-ux -- demo` runs a synthetic demo with no desktop permissions or model calls; `npm run mod-ux -- try plugins/dividend/ux-evals/pane.json` runs a scenario in the real app (it uses your pointer, so hands off until it prints a result).

## Contributing

Issues and pull requests are welcome - see [CONTRIBUTING.md](CONTRIBUTING.md). Please send security reports to opensource@mint.security.

## License

[Apache-2.0](LICENSE)
