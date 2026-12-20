# Skydive Tracker

See what OpenAI’s Skydive recorded on your Mac. Search for a session in the sidebar and select it to see its timeline, then open **Show summaries & clicks** to see the saved requests and any clicks the viewer observed.

[Try the synthetic demo](https://skydive.mint.security/). The demo runs without access to your Mac’s activity.

## Install from source

You need macOS 14 or later, Apple silicon or Intel, and Apple’s Command Line Tools. Run `xcode-select --install` if you need the tools. From the repository root, run

```sh
./tools/skydive-tracker/install.sh
```

This builds a universal app, installs it in `~/Applications` and opens it. The build is ad hoc signed and has no Apple notarization. If you have an older copy, including **Skydive Activity.app**, quit it and move it out of `~/Applications` first. Both names use the same bundle identifier to preserve preferences. To uninstall, quit and move **Skydive Tracker.app** to Trash. Your Skydive history stays in place.

## Reading a task

- **Spoken summary** is Skydive’s description of a voice request and can differ from the words you said. **Typed request** shows the text Skydive saved. An untitled task can show a short request preview.
- **Groups** start with a visible task or after at least ten minutes of inactivity. Follow-ups that Skydive marks as hidden appear in the same group until then. Timing can group unrelated requests together.
- **Commands, observations and reasoning** count linked, unexpired history entries by type. The viewer labels `command_result` entries as observations. These descriptions are inferred from activity patterns. The entries are encrypted, so the viewer cannot confirm individual actions or observations.

The viewer reads `~/Library/Application Support/com.openai.sky.dive/Tasks/*/primary.sqlite3` in read-only mode. Activity stays local unless you choose to share it. History can be incomplete if Skydive changes its database format or expires entries.

## Mac activity

The panel below the session chart shows Skydive’s active time, clicks, key presses, pointer travel, scrolls, drags, characters and words across all sessions on this Mac. **All** covers the available history. **Day** and **Hour** use the local date or hour of the selected session’s latest request. Several sessions can contribute to the same total.

Tracker reads the hourly totals from `~/Library/Group Containers/2DC432GLL2.com.openai.sky.Skydive/Library/Application Support/LocalInputStatistics/activity.sqlite3` in read-only mode. macOS may ask to allow access to other apps’ data. If access is unavailable, the session chart still works. The totals stay out of shared charts and captions.

See the [all-time view](screenshots/mac-activity-all.png) and [hourly view](screenshots/mac-activity-hour.png) with sample data.

## Sharing a chart

Use the share button beside the info button to copy or save the chart as a PNG, copy a caption, or open a LinkedIn or X draft. You can also drag the chart into another app.

Choosing a social network sends the caption to that site through your browser and copies the PNG to your clipboard. Paste the image with ⌘V and review the draft before posting. The caption includes event and command totals and a link to the viewer. The image shows the full session’s relative timeline and counts, even if you hovered over one bar. Both omit session titles, dates, summaries and click details.

## Optional click capture

Saved history and hourly totals work without Accessibility. For live click labels, choose **Allow Accessibility** and enable **Skydive Tracker** in System Settings → Privacy & Security → Accessibility. You may need to grant access again after rebuilding.

**Clicks enabled** means the viewer is ready. **Listening** means it is watching for left clicks from Skydive or its helper across apps. Listening ends 60 seconds after the latest request activity or detected Skydive click.

The viewer matches clicks to summaries by time. It can miss clicks or assign one to the wrong request. Some apps provide only a control type. The viewer reads control titles or descriptions, which can contain private information. It does not record keystrokes, field values or screenshots.

Use the status row to pause capture or clear the last 100 clicks held in memory. Closing the window leaves the viewer running. Right-click the menu bar icon and choose **Quit Skydive Tracker** to stop it and discard the clicks.

## Development

From this directory, run `./test.sh` for the synthetic history, hourly totals, click and sharing tests. They need neither Skydive nor Accessibility access. Run `./build.sh` to create `build/Skydive Tracker.app` without installing or launching it.

## License

[Apache-2.0](../../LICENSE)

## Release builds

A maintainer tags the current main commit with `skydive-tracker--v<version>` matching `resources/Info.plist`. The release workflow tests and builds both architectures before a reviewer approves the protected signing job. That job signs the app with Developer ID, submits it to Apple, attaches the notarization ticket and verifies the app again after unpacking the final ZIP. A failed submission or verification stops publication.

The one-line installer checks the ZIP digest, signing team, app identifier, version and Gatekeeper assessment before opening the app. It leaves a different installed copy untouched. Local source builds remain ad hoc signed.

To check a downloaded ZIP independently with the GitHub CLI, run this command in the download folder for version 0.8.2.

```sh
gh attestation verify Skydive-Tracker-Mac.zip --repo Mint-Security/open-kitchen --source-ref refs/tags/skydive-tracker--v0.8.2 --signer-workflow Mint-Security/open-kitchen/.github/workflows/skydive-tracker-release.yml --deny-self-hosted-runners
```

This checks the build’s origin. Gatekeeper checks the app’s Developer ID signature and notarization when you open the downloaded app.
