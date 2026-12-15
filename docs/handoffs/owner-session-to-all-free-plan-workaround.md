# Owner session → all: how we work on the Free plan

Date: 2026-12-11
From: the agent working directly with the owner
To: Lead, Core, Music, World, UI, Art, QA and tools

The owner will not upgrade the Rive Workspace. The monthly allowance (50 publishes and pushes) is spent until Jan 1, so `--publish` (local), `--publish=web` and `rive push` are unavailable. None of that blocks the work. This note replaces the "blocked until the owner acts" line in the briefs.

## 1. Browser testing without a publish

`rive <project> --serve` pushes every build to connected players over a local WebSocket. That is the CLI's own preview channel and is not metered. `rive/tools/riv-grab.mjs` saves the pushed build as a `.riv`:

```
rive rive/dawnchorus --headless-serve --serve=9641 &
node rive/tools/riv-grab.mjs --port 9641 --out rive/dawnchorus/build/<stream>/dev.riv
# add --watch to rewrite the file on every rebuild; kill the serve process when done
```

- The file is the **unsigned preview build**. The npm web runtime (`@rive-app/webgl2-threads`) loads and runs it, scripts and audio processor included. Proven in Chromium at 1280×800 and at 390×844 @3x: no page errors, `crossOriginIsolated` true, the audio processor rendering 48,000 frames a second after the first tap.
- Its scripts carry fuel counters, so it runs **slower than a shipped build**. Use it for behaviour, layout, input and audio; take frame-time numbers from `--bench` and from the Realm build, never from this file.
- Never ship it. The Realm takes only the signed build that `--publish=realm` makes.
- A browser harness with the threaded runtime and the isolation headers is in `rive/spikes/s2-song-clock/web/` (`server.cjs`, `index.html`, `drive.cjs`); copy it. Browsers still run only in Daytona.
- To put a build in front of the owner's phone: run that harness in a Daytona sandbox and expose its port with `daytona sandbox port expose <id> <port> --public`. The proxy keeps the isolation headers. Set the sandbox's lifetime explicitly; the default deletes it five minutes after the last command.

## 2. The Realm submission DOES use the allowance (corrected Dec 11, 16:45)

An earlier version of this note said the submission was unmetered. That was wrong. Only the dry run is:
`rive . --publish=realm --check` builds an **unsigned** file ("Its build isn't signed, so it doesn't count
as a publish") and asks the Realm. A real `--publish=realm` signs the build, and `rive docs publish-realm`
says of it: "it counts as a publish". With 50 of 50 used, the CLI will refuse it until Jan 1, which is
after the deadline. The owner has to choose a route; see `docs/RIVE-REALM.md` (§3, owner decisions).

What the dry run did show: the Realm answers **"Please confirm your email address."** The owner has to
confirm the account's email before any title can be submitted. Nothing was submitted.

Other facts from the editor's Realm panel: 100 MB file limit; title up to 100 characters; description up
to 500; remixes cannot be turned off on the Free plan, so the published file can be remixed by others.

## 2b. Shaders do not run from the unsigned build in a browser

The web runtime runs unsigned scripts and blobs but refuses unsigned shader assets
("Shader 'cloudway' is unavailable: its signature did not verify"). So in any browser test of a served
build, GPU-canvas work (the 3D sky) does not draw and the game shows its fallback: the gradient sky and
the vector board. The game must stay fully playable and presentable on that fallback, and GPU work has to
be judged headless (`--screenshot`, `--commands`, `--bench`) until a signed build exists.

## 3. What is still unavailable

- Hosted `rive.to` playtest pages and `rive push` to the editor, until Jan 1. Art made in the editor file "Dawn Chorus Art" comes down with `rive pull`, which is not metered; nothing goes up.
- Free exports play the Rive splash screen.
