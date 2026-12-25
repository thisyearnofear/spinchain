# Competition review + honest odds (2026-12-25)

Data pulled live: Rive Realm feed API (`api.rive.app/api/realm/feed`, 287
titles), Contra `#RiveRealmChallenge` topic (Trending + Recent) and guidelines
page, rive.app/pricing, and our own title's counts.

## The field

**Rive Realm (287 titles in the feed, 166 approved since Dec 15)**

| | |
|---|---|
| Median plays per title | 21 |
| Titles with ≥ 1,000 plays | 13 |
| Titles with ≥ 250 plays (the royalty player bar) | 27 |
| Median average play time | 56 s (top quartile 97 s) |
| **SpinChain - Dawn Chorus** | **4 plays, 45 s total, 11 s avg, 0 likes/comments/shares — 267th of 287 by plays** |

Top of the Realm by plays:

| Title | Plays | Avg | Who | Note |
|---|---|---|---|---|
| Hot Keys | 10,382 | 95 s | Guido Rosso | typing game — Rive's founder (showcase, not a challenge entry) |
| Bicycle Kicks | 10,092 | 145 s | Guido Rosso | street football — same |
| Dead End Drive | 3,481 | 81 s | Guido Rosso + JC | "characters rigged and animated by JC in the Rive Editor, everything else CLI" — the human-touch poster child |
| Realm Buster | 2,703 | 135 s | Jerry Liu | cosmic trick-shot, 8 sectors |
| DRIVE | 2,031 | 84 s | Ashley Best | 6 tilt-shift tracks on tiny planets |
| Amor Amor | 1,740 | 25 s | JcToon | animated short, bones + frame-by-frame, recorded SFX |
| KAI SX-01 | 1,640 | 90 s | Alejandro Silva | modular synth you play in the browser |
| GHOUL TABLE | 1,613 | 177 s | Ashley Best | haunted pool, 20 cursed cue balls |
| Replay Ridge | 1,459 | 211 s | Otto Replay | 3D time trial with ghost rewind |
| Magic Alley | 1,435 | 140 s | lance_snider | hidden-object game **drawn entirely by hand** |
| The Last Dockwalker | 1,278 | 179 s | Ashley Best | physics puzzle-platformer |
| Bakuon Rush | 1,054 | 112 s | Jerry Liu | **arcade rhythm game** on a neon highway — direct genre neighbour |
| GUMMY DROPS | 857 | 271 s | Ross Plaskow | 50 levels of glossy sweets (Ross is also a judge) |

**Contra `#RiveRealmChallenge` (recent posts, Dec 21–25)** — the serious entries:

- **Ayush Shukla — Twelve Blades**: 3D samurai fighter, 12 samurai, 4 arenas,
  ink-painting look. Also **The Last Light**: cinematic story game, own 3D
  renderer in AnimaScript + WGSL, 1M+ vertices, ~300 lights, 54-person crowd,
  Blender-rigged/skinned/animated characters, **voiced cutscenes**, mixed score.
  These two look like the frontrunners.
- **Ani Plankova — PAWS ATV Snow Madness**: real-time 3D ATV race, 4 levels,
  WGSL, 360 spins + nitro.
- **Arts Coder — Gritwick**: climbing game, five-part mountain, drag both hands.
- **종혁 임 — Last Train Home**: interactive story on Seoul's last subway,
  characters/scenery/motion/drag made directly in the editor.
- **Anderton Medeiros — Rude Table**: table tennis against a living, cheating
  table that trash-talks.
- **Jeffry Miguel — The World of Elias: The Yard**: playable 3D anime world.
- **Jackie Lai — Paw over Paw**: two-joystick climbing game, 4 modes.
- **Bartek Radziejewski** (coloring game, "5161 iteration"), **Malick Murtaza**
  (dragon, Blender + Rive), **Otto Replay** (Replay Ridge), **Doug Silkstone**.

**Judges:** Mike Sunday (Storytelling at Rive), Chane Hollander (Technical
Program Manager at Netflix), Ross Plaskow (Creative Technologist at Rive — who
also has an entry, GUMMY DROPS).

**Prizes:** 1st $5,000 · 2nd $3,000 · 3rd $2,000. 7 days left (closes Jan 1,
11:59pm PST).

**Rubric (40 pts):** creative concept and vision 10 · depth of experience 10 ·
human touch 10 · interactive motion design 5 · execution and polish 5.
Guidelines on human touch, verbatim: *"If you use agents or the Rive CLI, don't
stop there. Take your project further in the Rive Editor and bring your own
art, style, and motion sensibility to make it uniquely yours."*

## Where SpinChain - Dawn Chorus sits (honest scoring)

| Criterion | Ours | Frontrunners | Why |
|---|---|---|---|
| Concept / vision | 5–6 | 8–9 | The instrument-ride hook ("the road is the score, every stroke plays the lead") is genuinely different, but the field is full of strong concepts and one direct rhythm neighbour (Bakuon Rush) already has 1,054 plays. |
| Depth | 5–6 | 8–9 | 3 routes × 3 levels, holds, two-lane chords, sprint, groove→dawn, musicians, medals, 77–84 s songs. Against: 50 levels, 8 sectors, 6 tracks, 4 arenas + 12 fighters, voiced story games. |
| Human touch | 4 | 8–10 | We have a hand-drawn wordmark + 3 route cards + 3 medals (82 shapes, file 2821712). Against: everything hand-drawn (Magic Alley), rigged/animated characters in the editor (Dead End Drive, The Last Light, Last Train Home), frame-by-frame animation (Amor Amor), 50 hand-drawn levels (GUMMY DROPS). |
| Motion design | 3 | 4–5 | All motion is scripted; the state machine's only animation is an empty 60 s `Live`. No authored transitions or character states. |
| Polish | 3–4 | 4–5 | 25 MB first load, weak Meshy rider mesh, Free-plan splash, no device pass yet, 0 social proof. |
| **Total** | **~21–24 / 40** | **~32–39** | |

## Odds

- **1st place:** ~1%. The Last Light / Twelve Blades are in a different weight
  class (voiced 3D story, own renderer, rigged cast).
- **Any prize (top 3):** ~3–5%. A field of 10–15 strong entries sits above us
  on human touch and depth; three of five rubric criteria favour them.
- **Top 10 / a credible, remembered entry:** ~35–45%. The concept is
  distinctive and the build is real (live, playable, no bugs found headless);
  judges who value an original mechanic over art hours could rank it higher.
- **Royalties (separate from the prize):** currently zero. Rive's monetization
  page (not the email — the email says 50 h, the page says **10 qualifying
  hours**) requires: title approved ✓, **10 qualifying hours** from signed-in
  players in the last 90 days (capped at 1 h/day per player; your own play
  doesn't count), **250 signed-in players**, **Cadet plan or above**, then
  apply; paid monthly via Stripe once owed $50. We are at 4 plays / 45 s / 0 of
  250 / Free plan. Cadet is $9/seat/mo (also removes the splash screen and
  raises publishes to 500/month).

**Plan:** the actions below are written up as an implementation plan with
ratings now vs target — `docs/RIVE-REALM-TOP-TIER-PLAN.md`.

## What would move the needle in the next 7 days

1. **Submit + post the social entry today** (required: post on X/LinkedIn/
   Instagram tagging @rive_app with the 30 s+ video and the Realm link — it is
   part of the submission requirements, not optional).
2. **Device pass** (iOS Safari + Android Chrome, sound on) — polish points and
   no surprises on the judges' phones.
3. **Cadet ($9) decision**: kills the splash screen on the live title (polish),
   unlocks royalty qualification, 500 publishes/month. Cheap for what it fixes.
4. **One more handwork pass if the owner has an hour**: the highest-value
   human-touch additions are a hand-drawn rider/musician (2D artboard) or a
   hand-keyed title reveal — anything that turns "3 icons + wordmark" into
   "art + motion". Even a hand-drawn results frame or route-select backdrop
   helps.
5. **Drive plays**: post the Realm link in the Rive community/Realm feed and to
   friends (every signed-in friend who plays counts toward the 250). 4 plays is
   invisible; 250 is the royalty bar.
6. **Trim the 25 MB load** if there is time (rider mesh 2.9 MB, audio bitrates)
   — polish and phone load.

**Bottom line:** we have a real, live, distinct game — but on this rubric and
against this field I'd put the chance of winning a prize at **~3–5%**, and
1st place at **~1%**. The value of the submission is the live title, the
royalty path (after Cadet + a player push) and the SpinChain harvest, not the
podium. If the owner can add one strong hand-made pass and get the social post
out, the odds move a little; they do not move to favourite without the kind of
art/animation the frontrunners have.
