# Dawn Chorus — final submission package (owner review draft)

> Part of the [playable orchestra plan](../dawn-chorus/README.md).

**Status: DRAFT for owner approval — nothing posted.** Deadline 2027-01-01
11:59 pm PT. Written 2027-01-01 ~19:50 UTC so approval tonight is a quick
review, not a write. The handwork note has a bracketed slot that depends on
the owner's editor pass — fill it truthfully once the pass is done or cut it
if the pass does not land.

## What gets submitted where

| Requirement | Artifact | State |
|---|---|---|
| Short description | §1 below | draft ready |
| Project video | `build/dev-e-candidate/dawn-chorus-rescue-trailer.mp4` (63.3 s) — pre-groove copy; refresh after final art/mix | candidate ready, refresh after editor art lands |
| Handwork note | §2 below | needs the owner-pass sentence decided |
| Rive Realm invite/embed link | https://rive.app/realm/posts/dawn-chorus-yjpg99 | **Last recorded publish: 747b1f5 on Jan 1; verify after republish** |
| Public social post tagging @rive_app | §4 below, with the 36.7 s social cut (pre-groove; refresh after final art/mix) | draft ready |

## 1. Contra post copy

**Title:** SpinChain - Dawn Chorus — a rhythm ride you play as an instrument

**Short description:**
Ride to the beat, wake the whale, and turn a sleeping world to dawn. First
Light is yours to cast.

**Long description:**

The sun has forgotten how to rise. Ride the cloud road, play the melody on
the glass harps, and wake the orchestra that brings the morning back.

Every clean phrase casts a **Dawnwave** down the causeway. It lights the
road and fields. Accurate play wakes the musicians, one by one.

Accurate play charges the **First Light** sigil. When it reads READY, press
**Space** or tap the sigil to cast: four seconds of double points and a wave
that rolls the dawn further. Save it or spend it — if you never cast, the
finale catches it for you. Each awakened musician changes the rules: the
whale's **Sustain** forgives the first missed note of a phrase, the flock's
**Tailwind** charges First Light faster, and, where present, the citadel's
**Resonance** strengthens every wave. Misses push back — the dusk relapse cools the world —
and a clean phrase recovers it. The results screen is a **Dawn Portrait** of
what you woke: grade, world-woken percent, clean phrases, musicians.

Five routes across cloud kingdom, neon city and garden sanctuaries, three
levels each, holds, chords, a four-lane Virtuoso mode and a daily ride.

Built as a single Rive file: AnimaScript drives the clock, judging, synth,
HUD and First Light state, and a GPU Canvas 3D world (WGSL) with compact
Blender-generated meshes instanced across the biomes.

## 2. Handwork note (required: "what was created or refined by hand in the Rive Editor")

Base version, true today:

> The Dawn Chorus wordmark, the first three route cards (First Light,
> Tailwind, Stormbreak) and the three medal icons were drawn by hand in the
> Rive Editor — 82 vector shapes in seven groups. Everything else — the 3D
> biomes, whale, cyclist, HUD, music, charts, the Dawn Sigil vector art, and
> all animation motion — was built with agents, scripts and headless Blender,
> and is documented as such in the project's PROVENANCE.md.

**[OWNER PASS SLOT — replace or extend the first sentence if the editor pass
lands, for example:]**

> In the Rive Editor I hand-drew the Dawn Sigil (bell-sun core, etched ring,
> eight pin petals, relapse overlay) and inked the Highwater and First Sun
> route-card motifs, [exactly as the owner writes it — with the process video
> linked]. The wordmark, first three route cards and medal icons were also
> hand-drawn in the editor. The sigil's charging/spring motion and everything
> systemic is script-driven; the project's PROVENANCE.md itemises the split.

## 3. Honesty notes (internal — do not post, but answer consistently if asked)

- 13.4 MB build; free-plan splash screen; sound required.
- Trailer/social videos are scripted autopilot headless captures, not human
  performance or device recordings; routes 4-5 film audio is a documented
  representative reconstruction of the fallback mix + bells.
- Real-device QA status: state plainly what was or was not tested.
- Dev C sigil/cards/results motion are agent-authored vector art and scripted
  springs unless the owner's editor pass replaces them — never claim otherwise.

## 4. Social post draft (X, after publish — 36.7 s social cut attached)

> The sun has forgotten how to rise. Ride the beat, cast First Light, wake
> the sky whale and bring the morning back — SpinChain - Dawn Chorus, a
> multi-biome 3D rhythm game built in a single Rive file.
> https://rive.app/realm/posts/dawn-chorus-yjpg99 @rive_app #RiveRealm

Alt text: "Vertical game capture: a cyclist rides a glowing cloud causeway at
night; as notes are struck, a wavefront lights the road, a sky whale wakes
and the world turns to sunrise, ending on a results screen that reads 'You
woke the morning'."

## 5. Publish checklist (only with separate owner approvals)

Follow the release gate in the
[current plan](../dawn-chorus/README.md); do not treat this checklist as
permission to log in, publish or post.

1. `rive login` (owner approves the device code in a browser).
2. `cd rive/dawnchorus && rive . --verify` — expect 0 errors / ~25 warnings.
3. `rive . --publish=realm --check` — read the preflight carefully.
4. `rive . --publish=realm` — record build size/hash/time in
   `docs/RIVE-REALM.md` §7.
5. Open the live link on desktop, play 60 seconds: First Light charge/cast,
   wave, relapse.
6. Then device QA (runbook §5) on owner hardware, then Contra + social.
