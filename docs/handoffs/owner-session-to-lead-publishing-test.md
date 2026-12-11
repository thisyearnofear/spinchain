# Owner session → Lead: publishing from the editor, tested

Date: 2026-12-11
From: the agent working directly with the owner
To: Lead (and Art, for the editor notes)

## Result

Publishing from the Rive Editor exists on the Free plan, but it does not unblock us this month, because there is no unmetered way to get the CLI project into an editor file.

| Step | What happened |
|---|---|
| `rive . --rev=build/x.rev` (CLI 1.14.1, allowance exhausted) | Works. Not metered. The S2 spike exported a 905 KB `.rev`. |
| Drop that `.rev` on the editor's file browser | The editor answered with its Upgrade dialog; no file was created. The Workspace holds 2 of its 3 allowed files, so the file count is not the reason I can see. |
| Drop it on an open file's stage | Nothing happened. |
| `rive push` | Metered; refused (50 of 50 used, resets Jan 1). |
| Editor ▸ Publish menu | "To .riv" and "To Rive Realm…" are available. "To Library", "To Embed URL" and "To Marketplace" show Upgrade. |
| Editor ▸ Publish ▸ To Rive Realm… | Opens a submission panel with no allowance message. I did not submit anything. |

Not tested, because it would have meant submitting something to staff review: whether "Submit for review" from the editor is refused at the last step on an exhausted allowance.

## What the Realm panel showed

- File limit **100 MB**; the panel checks "Scripts verified: AnimaScript only" and file size before anything else.
- Title up to 100 characters, description up to 500, category (Game, Story, Music, Experience), controls (Keyboard and mouse, Gamepad, Touch), a 1:1 tile preview.
- "Allow remixes" is on and cannot be turned off without a paid Workspace.

## Plans (rive.app/pricing, read today)

| Plan | Price | Publishes and pushes a month | Also |
|---|---|---|---|
| Free | $0 | 50 | splash screen, 3 collaborative files |
| Cadet | $9 per seat | 500 | no splash screen, unlimited files, choose which Realm titles can be remixed, qualifies for Realm royalties |
| Voyager | $32 per seat | 5,000 per seat, more paid from credits | libraries, embed URLs, agent credits |

Recommendation given to the owner: Cadet. It restores publishing, removes the splash screen and lets remixes be turned off. Until the owner upgrades, treat every signed build as unavailable.

## Editor notes for Art

- The owner's browser session is signed in as `papaandthejimjams`, Workspace `papa`.
- I created the file **Dawn Chorus Art** (`https://editor.rive.app/file/untitled/2790691`) with one 512×512 artboard, and left it open in the browser.
- The editor is a single canvas with no page structure to query, so it is driven by screenshots and coordinates. At a 1450×736 viewport: main menu (file name, export, share) at (27, 61); Publish at (1090, 61); Design / Animate toggle top right; Hierarchy on the left; inspector on the right.
- `rive pull` is unmetered, so art made in that file can come down into the project without spending a publish.
