// Game core: the song clock, input, judging and the board feed (contracts
// 3.1, 3.3 and 3.5). Music's Engine publishes the clock; this script starts it
// on the first input because web audio needs a gesture.

import { Layout, Context } from "rive/host";
import { KeyboardEvent, PointerEvent, GamepadEvent } from "rive/events";
import { Audio, AudioHandle, AudioSource, AudioSound, AudioStream } from "rive/audio";
import { Snapshot } from "rive/shared";
import { date, time } from "rive/os";
import { PropertyBoolean, PropertyEnum, PropertyNumber, PropertyString } from "rive/data";

import { SongPack, Song, Chart } from "./songpack";
import { Engine, EngineArgs, EngineKnobs, EngineState } from "../music/engine";
import { board } from "./notes";
import {
    buttons, buttonsFor, ButtonList, routeCardsY,
    BTN_CRUISE, BTN_RHYTHM, BTN_VIRTUOSO, BTN_HOWTO, BTN_SYNC,
    BTN_SKIP, BTN_MINUS, BTN_PLUS, BTN_DONE,
    BTN_PAUSE, BTN_RESUME, BTN_RESTART, BTN_QUIT, BTN_AGAIN, BTN_LEVELS,
    BTN_ROUTE1, BTN_ROUTE2, BTN_ROUTE3, BTN_ROUTE4, BTN_ROUTE5, BTN_DAILY, BTN_ENCORE,
    BTN_WAKE,
} from "../ui/buttons";

const KEY_SPACE = 32;
const KEY_A = 65;
const KEY_D = 68;
const KEY_F = 70;
const KEY_J = 74;
const KEY_K = 75;
const KEY_P = 80;
const KEY_ESC = 256;
const KEY_ENTER = 257;
const KEY_RIGHT = 262;
const KEY_LEFT = 263;
const KEY_DOWN = 264;
const KEY_UP = 265;

// The screen enum (contract 3.4): Core is the only writer; UI and World read.
// Screen indexes match the enum order: 0 title, 1 routes, 2 howto,
// 3 calibrate, 4 ride, 5 pause, 6 results.

const FADE_SECONDS = 0.28;
const OFFSET_STEP_MS = 5;
const OFFSET_MIN_MS = -150;
const OFFSET_MAX_MS = 300;
const HOWTO_HITS = 8;
const HOWTO_PASS = 6; // hits in a row needed to graduate
const RESUME_GRACE_SECONDS = 1.0;
const MAX_POINTERS = 8;

class Hit {
    t: i32 = 0;
    len: i32 = 0;
    lane: i32 = 0;
    phrase: i32 = 0;
    judged: bool = false;
    grade: i32 = -1; // 0 perfect, 1 great, 2 good, 3 miss
    // Chords (contract 3): chart notes carry a multi-bit laneMask, expanded
    // per lane in loadRun; hits sharing one tick form a chord group.
    // chordSize > 1 means this lane is judged only as part of its chord.
    // pressAt/pressDelta record a pending chord lane's press (clockSeconds
    // and its |delta| to the tick) until the group resolves; -1 = unpressed.
    chordSize: i32 = 1;
    pressAt: f64 = -1;
    pressDelta: f64 = 0;
}

// Contract 3 chord rule: every lane of a chord must be pressed within this
// span of the first lane's press (see press() for the full semantics).
const CHORD_WINDOW_SECONDS = 0.06;

const MAX_MUSICIANS = 6;
// MP3 decode lead-in inside a streamed stem, measured offline with
// --render-audio (build/t2/decode-delay.txt). The clock subtracts it.
const DECODE_DELAY = 0.0668;
const LEAD_DUCK = 0.15;
const MAX_STEM_SLOTS = 8; // sky + lead + up to 6 musicians

export class GameCore extends Layout {
    pack: SongPack = new SongPack();
    song: Song? = null;
    chart: Chart? = null;
    hits: Array<Hit> = [];

    snapshot: Snapshot<EngineState> = Snapshot.create<EngineState>();
    latest: EngineState = new EngineState();
    knobs: Snapshot<EngineKnobs> = Snapshot.create<EngineKnobs>();
    knobValues: EngineKnobs = new EngineKnobs();
    streams: Array<AudioStream> = [];
    player: AudioHandle? = null;
    mix: AudioSource? = null;
    sound: AudioSound? = null;

    audioStarted: bool = false;
    clickEngine: bool = false; // the running engine is the click track, no stems
    useFallback: bool = false;
    hadAudioClock: bool = false;
    fallbackSoundClock: bool = false;
    audioWait: f64 = 0;
    lastSongFrames: f64 = -1;
    stallTime: f64 = 0;
    runClock: f64 = 0;
    rawSeconds: f64 = -4;
    countInSeconds: f64 = 4;

    level: i32 = 1;
    routeId: i32 = 1;
    // Daily ride (songs.bin v2): today's precomputed chart set, toggled from
    // the routes screen. Off = the normal route chart.
    dailyMode: bool = false;
    dailyDate: string = "";
    // Encore: each encore restarts the same chart keeping the score and the
    // streak; the loop count shows on the HUD.
    encoreLoop: i32 = 0;
    loadedLevel: i32 = -1;
    loadedRoute: i32 = -1;
    audioOffsetMs: f64 = 0;
    windowSetting: i32 = 0;
    noteSpeed: f64 = 1;
    autopilot: i32 = 0;

    // Screen flow. Core is the only writer of `screen`; a 280 ms cross-fade
    // plays on every switch. `flowFromPick` marks the first-run chain
    // levels -> howto -> calibrate -> ride, which a visit runs once.
    screen: i32 = 0;
    screenPrev: i32 = -1;
    fadeT: f64 = 1;
    visitedRide: bool = false;
    // Practice onboarding: the first Cruise/Rhythm ride of a session waits
    // for two pad strokes before the count-in. Once done, it never returns.
    playedPads: bool = false;
    flowFromPick: bool = false;
    seenKeypad: bool = false;
    seenPointer: bool = false;
    seenGamepad: bool = false;
    bestMedals: StaticArray<f64> = new StaticArray<f64>(15); // route * 3 + level (5 routes)
    // Ghost of the best run (session-only): the best score per route x level
    // and its score curve sampled at 32 progress steps, so the HUD can show
    // the best and a live delta against it.
    bestScore: StaticArray<i32> = new StaticArray<i32>(15);
    ghostCurve: Array<i32> = [];
    runSamples: Array<i32> = [];
    lastSampleStep: i32 = -1;
    howtoStreak: i32 = 0;
    howtoJudged: i32 = 0;
    howtoStart: f64 = 0;

    width: f64 = 390;
    height: f64 = 844;

    judged: i32 = 0;
    perfect: i32 = 0;
    great: i32 = 0;
    good: i32 = 0;
    misses: i32 = 0;
    score: f64 = 0;
    streak: i32 = 0;
    hitSeq: i32 = 0;
    lastLane: i32 = -1;
    lastGrade: i32 = 0;
    finished: bool = false;
    clockState: i32 = 0;
    resultLine: string = "";

    // Phrases: indexes into `phraseIds`, a sorted list of the phrase numbers
    // the chart's notes carry. A phrase is clean when >= 80% of its chart
    // notes are hit (any grade but miss).
    phraseIds: Array<i32> = [];
    phraseTotal: Array<i32> = [];
    phraseHit: Array<i32> = [];
    phraseDone: Array<bool> = [];
    // Holds: index into `hits` of the note whose tail is currently held per
    // lane, or -1. The head is judged on press; the tail pays a bonus when
    // held to its release point (auto-completed if the key stays down), and
    // an early release simply forfeits the bonus — nothing is taken away.
    holdIdx: StaticArray<i32> = new StaticArray<i32>(4);
    // Touch holds follow the pointer that started them, not the position the
    // finger happens to be over when it lifts. A lane value of -1 is a free
    // slot; ids may be reused by the host.
    pointerIds: StaticArray<f64> = new StaticArray<f64>(MAX_POINTERS);
    pointerLanes: StaticArray<i32> = new StaticArray<i32>(MAX_POINTERS);
    holdsDone: i32 = 0;
    // Chord groups in this chart (same-tick lane sets) and how many were
    // pressed complete (all lanes within CHORD_WINDOW_SECONDS). Logged at
    // finish so a headless run can prove the chord path was exercised.
    chordsTotal: i32 = 0;
    chordsComplete: i32 = 0;

    phraseSeq: i32 = 0;
    phraseClean: bool = false;
    cleanPhrases: i32 = 0;
    // Whale Sustain: once the whale (musician 1) is awake, the first miss in
    // each phrase is forgiven when that phrase's cleanliness is scored.
    phraseForgiven: Array<bool> = [];
    failStreak: i32 = 0;
    // The chorus, T5 model: effort accumulates per hit quality and is never
    // removed. A musician wakes when effort crosses their threshold, so any
    // committed play brings the band in — clean play brings it in sooner and
    // louder (recentQuality swells the awake stems). Nothing is taken away:
    // once awake, a musician never sleeps.
    awake: StaticArray<bool> = new StaticArray<bool>(MAX_MUSICIANS);
    effort: f64 = 0;
    recentQuality: f64 = 0.7;
    wakeEffort: Array<f64> = [];
    // Idle detection: consecutive misses without a press auto-pause the ride
    // (the world told nothing to a player who had walked away).
    missStreak: i32 = 0;
    lastStrokeAt: f64 = -10;
    // Momentum: the speed of the ride made visible. Hits pedal harder (by
    // grade), misses bleed speed, and it coasts back toward a floor — the
    // ride never stops, because even a rough ride is still a ride. Perfects
    // charge the sprint; a full meter unleashes it: four seconds standing
    // on the pedals, world streaking past, points doubled.
    momentum: f64 = 0.3;
    // `sprintCharge` / `sprintLeft` keep their names for the existing HUD and
    // world bindings; First Light is the player-facing version of the same
    // meter: charge to READY through accurate play, then cast it with Space,
    // a gamepad south press, or a tap on the top-right sigil shelf.
    sprintCharge: f64 = 0;
    sprintLeft: f64 = 0;
    // First Light live-remix release tail: a short musical resolution on the
    // song clock that starts when the four-second bonus ends and lands on the
    // next 8th subdivision. It never extends the score bonus (points still
    // read sprintLeft) and never restarts the meter; releaseSeq is the
    // presentation/audio edge for the extra layer resolving into the earned
    // arrangement. Saved vs spent stays firstLightReady vs firstLightActive.
    firstLightReleaseLeft: f64 = 0;
    firstLightReleaseSeq: i32 = 0;
    // Dawnwave: one central cast function increments waveSeq; wavePower is
    // 1.0 for a clean phrase and 2.0 for First Light (plus Resonance).
    waveSeq: i32 = 0;
    wavePower: f64 = 0;
    phrasePower: f64 = 0;
    waveAt: f64 = 0;
    phraseAt: f64 = 0;
    firstLightSeq: i32 = 0;
    firstLightAt: f64 = 0;
    // A short dusk relapse after a miss or a broken phrase: dawn dims, then
    // recovers as the player finds the pocket again.
    duskRelapse: f64 = 0;
    // Dev C artboard motion: underdamped springs for the First Light sigil
    // READY/ACTIVE layers and a short settle timer for the picked route card.
    sigilReadyAnim: f64 = 0;
    sigilReadyVel: f64 = 0;
    sigilActiveAnim: f64 = 0;
    sigilActiveVel: f64 = 0;
    sigilRelapseAnim: f64 = 0;
    pickedRouteSeen: i32 = -1;
    pickedAge: f64 = 99;
    worldWokenValue: f64 = 0;
    finalWoken: f64 = 0;
    // Musician wake events: sequence, song-clock time and musician index.
    wakeSeq: i32 = 0;
    wakeAt: f64 = 0;
    wakeWho: i32 = -1;
    // Flow: long clean riding tips the world over — the dawn itself hurries
    // toward you and every stroke is worth half again. A single miss breaks
    // it; the peloton never judges, but the sky only burns for the steady.
    flowStreak: i32 = 0;
    flowValue: f64 = 0;
    // Groove: the pulse made visible. Hits fill it, misses spill it, and it
    // seeps back to a dark idle; the dawn, the road speed, the sky pad and
    // the lantern ring all read it live.
    groove: f64 = 0.3;
    timingText: string = "";
    timingUntil: f64 = 0;
    // After a resume, late input stays hittable briefly once input is live
    // again. In the stem path that is after the one-bar click count-in; in
    // the fallback mix it is immediate.
    graceUntil: f64 = 0;
    gracePending: bool = false;
    resumeCountingSeen: bool = false;
    nextWakeOrder: i32 = 0;
    leadDucked: bool = false;
    trigSeq: i32 = 0;
    trigSlot: i32 = 0;
    flourishPitch: Array<f64> = [];
    flourishAt: Array<f64> = [];
    // Player/band exchange: short answers scheduled in the rests a successful
    // stroke leaves. They sound on the processor's answer voice, never on a
    // missed note or the struck tick itself, and freeze with the song clock.
    answerPitch: Array<f64> = [];
    answerAt: Array<f64> = [];
    answerVel: Array<f64> = [];
    answerLen: Array<f64> = [];
    lastAnswerTick: i32 = -1;
    answerLogCount: i32 = 0;
    answersFired: i32 = 0;
    pitchAtTick: Array<i32> = [];
    pitchValues: Array<Array<i32>> = [];
    medals: i32 = 0;
    progressValue: f64 = 0;
    dawnValue: f64 = 0;
    finishedAt: f64 = 0;
    // Song tick when the whale (musician 1) woke this run; -1 while it sleeps.
    // whaleWake counts ticks from here so the sky's leap runs on the song
    // clock and pauses with it.
    whaleWakeTick: f64 = -1;

    ctx: Context? = null;

    pLevel: PropertyNumber? = null;
    pRouteId: PropertyNumber? = null;
    pAudioOffset: PropertyNumber? = null;
    pWindow: PropertyNumber? = null;
    pNoteSpeed: PropertyNumber? = null;
    pAutopilot: PropertyNumber? = null;

    pSongTicks: PropertyNumber? = null;
    pSongSeconds: PropertyNumber? = null;
    pCountIn: PropertyNumber? = null;
    pBeatPhase: PropertyNumber? = null;
    pBar: PropertyNumber? = null;
    pBeatsPerBar: PropertyNumber? = null;
    pSection: PropertyNumber? = null;
    pClockState: PropertyNumber? = null;
    pScore: PropertyNumber? = null;
    pStreak: PropertyNumber? = null;
    pMultiplier: PropertyNumber? = null;
    pAccuracy: PropertyNumber? = null;
    pHitSeq: PropertyNumber? = null;
    pHitLane: PropertyNumber? = null;
    pHitGrade: PropertyNumber? = null;
    pStarted: PropertyBoolean? = null;
    pFinished: PropertyBoolean? = null;
    pResult: PropertyString? = null;
    pScreen: PropertyEnum? = null;
    pScreenPrev: PropertyEnum? = null;
    pFadeT: PropertyNumber? = null;
    pBestCruise: PropertyNumber? = null;
    pBestRhythm: PropertyNumber? = null;
    pBestVirtuoso: PropertyNumber? = null;
    pCalibPhase: PropertyNumber? = null;
    pClicksLeft: PropertyNumber? = null;
    pHowtoLeft: PropertyNumber? = null;
    pKeypadSeen: PropertyBoolean? = null;
    pResultsT: PropertyNumber? = null;
    pChorusTotal: PropertyNumber? = null;
    pUnlocked2: PropertyNumber? = null;
    pUnlocked3: PropertyNumber? = null;
    pUnlocked4: PropertyNumber? = null;
    pUnlocked5: PropertyNumber? = null;
    pRoutesInfo: PropertyString? = null;
    pHintMode: PropertyNumber? = null;
    pProgress: PropertyNumber? = null;
    pDawn: PropertyNumber? = null;
    pSpeed: PropertyNumber? = null;
    pNextLane: PropertyNumber? = null;
    pGroove: PropertyNumber? = null;
    pTiming: PropertyString? = null;
    pSprintCharge: PropertyNumber? = null;
    pSprinting: PropertyBoolean? = null;
    pPhraseSeq: PropertyNumber? = null;
    pPhraseClean: PropertyBoolean? = null;
    pCleanPhrases: PropertyNumber? = null;
    pWaveSeq: PropertyNumber? = null;
    pWavePower: PropertyNumber? = null;
    pPhrasePower: PropertyNumber? = null;
    pFirstLightReady: PropertyNumber? = null;
    pFirstLightActive: PropertyNumber? = null;
    pFirstLightSeq: PropertyNumber? = null;
    pFirstLightLeft: PropertyNumber? = null;
    pFirstLightRelease: PropertyNumber? = null;
    pWorldWoken: PropertyNumber? = null;
    pMusiciansAwake: PropertyNumber? = null;
    pDawnGrade: PropertyNumber? = null;
    pDuskRelapse: PropertyNumber? = null;
    pWaveAt: PropertyNumber? = null;
    pFirstLightAt: PropertyNumber? = null;
    pPhraseAt: PropertyNumber? = null;
    pWakeSeq: PropertyNumber? = null;
    pWakeAt: PropertyNumber? = null;
    pWakeWho: PropertyNumber? = null;
    pMedals: PropertyNumber? = null;
    pStalls: PropertyNumber? = null;
    pFinale: PropertyNumber? = null;
    pWhaleWake: PropertyNumber? = null;
    pPracticeStep: PropertyNumber? = null;
    // Hand-made artboard art (scene.rml ArtTitle / ArtCards / ArtMedals):
    // each parent group's opacity, position and scale is bound to one of
    // these numbers so the art shows only on its own screen and follows the
    // same layout the HUD uses; the child Nodes carry the picked/locked and
    // earned/unearned dimming.
    pCover: PropertyNumber? = null;
    pArtTitle: PropertyNumber? = null;
    pArtTitleX: PropertyNumber? = null;
    pArtTitleY: PropertyNumber? = null;
    pArtTitleSX: PropertyNumber? = null;
    pArtTitleSY: PropertyNumber? = null;
    pArtCards: PropertyNumber? = null;
    pArtCardsX: PropertyNumber? = null;
    pArtCardsY: PropertyNumber? = null;
    pArtCardsSX: PropertyNumber? = null;
    pArtCardsSY: PropertyNumber? = null;
    pArtCard1: PropertyNumber? = null;
    pArtCard2: PropertyNumber? = null;
    pArtCard3: PropertyNumber? = null;
    // Dev C artboard state: route 4-5 cards, card pick lift, medallion settle
    // and the Dawn Sigil state layers.
    pArtCards2: PropertyNumber? = null;
    pArtCards2X: PropertyNumber? = null;
    pArtCards2Y: PropertyNumber? = null;
    pArtCards2SX: PropertyNumber? = null;
    pArtCards2SY: PropertyNumber? = null;
    pArtCard4: PropertyNumber? = null;
    pArtCard5: PropertyNumber? = null;
    pArtCard4X: PropertyNumber? = null;
    pArtCard5X: PropertyNumber? = null;
    pArtCard1Y: PropertyNumber? = null;
    pArtCard2Y: PropertyNumber? = null;
    pArtCard3Y: PropertyNumber? = null;
    pArtCard4Y: PropertyNumber? = null;
    pArtCard5Y: PropertyNumber? = null;
    pArtMedal1SX: PropertyNumber? = null;
    pArtMedal1SY: PropertyNumber? = null;
    pArtMedal2SX: PropertyNumber? = null;
    pArtMedal2SY: PropertyNumber? = null;
    pArtMedal3SX: PropertyNumber? = null;
    pArtMedal3SY: PropertyNumber? = null;
    pArtMedal1Rot: PropertyNumber? = null;
    pArtMedal2Rot: PropertyNumber? = null;
    pArtMedal3Rot: PropertyNumber? = null;
    pArtSigil: PropertyNumber? = null;
    pArtSigilX: PropertyNumber? = null;
    pArtSigilY: PropertyNumber? = null;
    pArtSigilSX: PropertyNumber? = null;
    pArtSigilSY: PropertyNumber? = null;
    pArtSigilCore: PropertyNumber? = null;
    pArtSigilReady: PropertyNumber? = null;
    pArtSigilActive: PropertyNumber? = null;
    pArtSigilRelapse: PropertyNumber? = null;
    pArtSigilBoil1: PropertyNumber? = null;
    pArtSigilBoil2: PropertyNumber? = null;
    pArtSigilBoil3: PropertyNumber? = null;
    pArtSigilRay: StaticArray<PropertyNumber?> = new StaticArray<PropertyNumber?>(8);
    pArtMedals: PropertyNumber? = null;
    pArtMedalsX: PropertyNumber? = null;
    pArtMedalsY: PropertyNumber? = null;
    pArtMedal1: PropertyNumber? = null;
    pArtMedal2: PropertyNumber? = null;
    pArtMedal3: PropertyNumber? = null;
    pDailyOn: PropertyNumber? = null;
    pEncoreLoop: PropertyNumber? = null;
    pGhostBest: PropertyNumber? = null;
    pGhostDelta: PropertyNumber? = null;
    pAwake: StaticArray<PropertyNumber?> = new StaticArray<PropertyNumber?>(MAX_MUSICIANS);

    override init(context: Context): bool {
        this.ctx = context;
        let vm = context.viewModel();
        if (vm != null) {
            this.pLevel = vm.getNumber("level");
            this.pRouteId = vm.getNumber("routeId");
            this.pAudioOffset = vm.getNumber("audioOffsetMs");
            this.pWindow = vm.getNumber("windowSetting");
            this.pNoteSpeed = vm.getNumber("noteSpeed");
            this.pAutopilot = vm.getNumber("autopilot");

            this.pSongTicks = vm.getNumber("songTicks");
            this.pSongSeconds = vm.getNumber("songSeconds");
            this.pCountIn = vm.getNumber("countInSeconds");
            this.pBeatPhase = vm.getNumber("beatPhase");
            this.pBar = vm.getNumber("bar");
            this.pBeatsPerBar = vm.getNumber("beatsPerBar");
            this.pSection = vm.getNumber("sectionIndex");
            this.pClockState = vm.getNumber("clockState");
            this.pScore = vm.getNumber("score");
            this.pStreak = vm.getNumber("streak");
            this.pMultiplier = vm.getNumber("multiplier");
            this.pAccuracy = vm.getNumber("accuracy");
            this.pHitSeq = vm.getNumber("hitSeq");
            this.pHitLane = vm.getNumber("hitLane");
            this.pHitGrade = vm.getNumber("hitGrade");
            this.pStarted = vm.getBoolean("started");
            this.pFinished = vm.getBoolean("finished");
            this.pResult = vm.getString("resultLine");
            this.pScreen = vm.getEnum("screen");
            this.pScreenPrev = vm.getEnum("screenPrev");
            this.pFadeT = vm.getNumber("fadeT");
            this.pBestCruise = vm.getNumber("bestCruise");
            this.pBestRhythm = vm.getNumber("bestRhythm");
            this.pBestVirtuoso = vm.getNumber("bestVirtuoso");
            this.pCalibPhase = vm.getNumber("calibPhase");
            this.pClicksLeft = vm.getNumber("clicksLeft");
            this.pHowtoLeft = vm.getNumber("howtoLeft");
            this.pKeypadSeen = vm.getBoolean("keypadSeen");
            this.pResultsT = vm.getNumber("resultsT");
            this.pChorusTotal = vm.getNumber("chorusTotal");
            this.pUnlocked2 = vm.getNumber("unlocked2");
            this.pUnlocked3 = vm.getNumber("unlocked3");
            this.pUnlocked4 = vm.getNumber("unlocked4");
            this.pUnlocked5 = vm.getNumber("unlocked5");
            this.pRoutesInfo = vm.getString("routesInfo");
            this.pHintMode = vm.getNumber("hintMode");
            this.pProgress = vm.getNumber("progress");
            this.pDawn = vm.getNumber("dawn");
            this.pSpeed = vm.getNumber("speed");
            this.pNextLane = vm.getNumber("nextLane");
            this.pGroove = vm.getNumber("groove");
            this.pCover = vm.getNumber("coverShot");
            this.pArtTitle = vm.getNumber("artTitle");
            this.pArtTitleX = vm.getNumber("artTitleX");
            this.pArtTitleY = vm.getNumber("artTitleY");
            this.pArtTitleSX = vm.getNumber("artTitleSX");
            this.pArtTitleSY = vm.getNumber("artTitleSY");
            this.pArtCards = vm.getNumber("artCards");
            this.pArtCardsX = vm.getNumber("artCardsX");
            this.pArtCardsY = vm.getNumber("artCardsY");
            this.pArtCardsSX = vm.getNumber("artCardsSX");
            this.pArtCardsSY = vm.getNumber("artCardsSY");
            this.pArtCard1 = vm.getNumber("artCard1");
            this.pArtCard2 = vm.getNumber("artCard2");
            this.pArtCard3 = vm.getNumber("artCard3");
            this.pArtCards2 = vm.getNumber("artCards2");
            this.pArtCards2X = vm.getNumber("artCards2X");
            this.pArtCards2Y = vm.getNumber("artCards2Y");
            this.pArtCards2SX = vm.getNumber("artCards2SX");
            this.pArtCards2SY = vm.getNumber("artCards2SY");
            this.pArtCard4 = vm.getNumber("artCard4");
            this.pArtCard5 = vm.getNumber("artCard5");
            this.pArtCard4X = vm.getNumber("artCard4X");
            this.pArtCard5X = vm.getNumber("artCard5X");
            this.pArtCard1Y = vm.getNumber("artCard1Y");
            this.pArtCard2Y = vm.getNumber("artCard2Y");
            this.pArtCard3Y = vm.getNumber("artCard3Y");
            this.pArtCard4Y = vm.getNumber("artCard4Y");
            this.pArtCard5Y = vm.getNumber("artCard5Y");
            this.pArtMedal1SX = vm.getNumber("artMedal1SX");
            this.pArtMedal1SY = vm.getNumber("artMedal1SY");
            this.pArtMedal2SX = vm.getNumber("artMedal2SX");
            this.pArtMedal2SY = vm.getNumber("artMedal2SY");
            this.pArtMedal3SX = vm.getNumber("artMedal3SX");
            this.pArtMedal3SY = vm.getNumber("artMedal3SY");
            this.pArtMedal1Rot = vm.getNumber("artMedal1Rot");
            this.pArtMedal2Rot = vm.getNumber("artMedal2Rot");
            this.pArtMedal3Rot = vm.getNumber("artMedal3Rot");
            this.pArtSigil = vm.getNumber("artSigil");
            this.pArtSigilX = vm.getNumber("artSigilX");
            this.pArtSigilY = vm.getNumber("artSigilY");
            this.pArtSigilSX = vm.getNumber("artSigilSX");
            this.pArtSigilSY = vm.getNumber("artSigilSY");
            this.pArtSigilCore = vm.getNumber("artSigilCore");
            this.pArtSigilReady = vm.getNumber("artSigilReady");
            this.pArtSigilActive = vm.getNumber("artSigilActive");
            this.pArtSigilRelapse = vm.getNumber("artSigilRelapse");
            this.pArtSigilBoil1 = vm.getNumber("artSigilBoil1");
            this.pArtSigilBoil2 = vm.getNumber("artSigilBoil2");
            this.pArtSigilBoil3 = vm.getNumber("artSigilBoil3");
            let rayNames = ["artSigilRay1", "artSigilRay2", "artSigilRay3", "artSigilRay4",
                "artSigilRay5", "artSigilRay6", "artSigilRay7", "artSigilRay8"];
            for (let i = 0; i < 8; i++) {
                this.pArtSigilRay[i] = vm.getNumber(rayNames[i]);
            }
            this.pArtMedals = vm.getNumber("artMedals");
            this.pArtMedalsX = vm.getNumber("artMedalsX");
            this.pArtMedalsY = vm.getNumber("artMedalsY");
            this.pArtMedal1 = vm.getNumber("artMedal1");
            this.pArtMedal2 = vm.getNumber("artMedal2");
            this.pArtMedal3 = vm.getNumber("artMedal3");
            this.pDailyOn = vm.getNumber("dailyOn");
            this.pEncoreLoop = vm.getNumber("encoreLoop");
            this.pGhostBest = vm.getNumber("ghostBest");
            this.pGhostDelta = vm.getNumber("ghostDelta");
            this.pTiming = vm.getString("timing");
            this.pSprintCharge = vm.getNumber("sprintCharge");
            this.pSprinting = vm.getBoolean("sprinting");
            this.pPhraseSeq = vm.getNumber("phraseSeq");
            this.pPhraseClean = vm.getBoolean("phraseClean");
            this.pCleanPhrases = vm.getNumber("cleanPhrases");
            this.pWaveSeq = vm.getNumber("waveSeq");
            this.pWavePower = vm.getNumber("wavePower");
            this.pPhrasePower = vm.getNumber("phrasePower");
            this.pFirstLightReady = vm.getNumber("firstLightReady");
            this.pFirstLightActive = vm.getNumber("firstLightActive");
            this.pFirstLightSeq = vm.getNumber("firstLightSeq");
            this.pFirstLightLeft = vm.getNumber("firstLightLeft");
            this.pFirstLightRelease = vm.getNumber("firstLightRelease");
            this.pWorldWoken = vm.getNumber("worldWoken");
            this.pMusiciansAwake = vm.getNumber("musiciansAwake");
            this.pDawnGrade = vm.getNumber("dawnGrade");
            this.pDuskRelapse = vm.getNumber("duskRelapse");
            this.pWaveAt = vm.getNumber("waveAt");
            this.pFirstLightAt = vm.getNumber("firstLightAt");
            this.pPhraseAt = vm.getNumber("phraseAt");
            this.pWakeSeq = vm.getNumber("wakeSeq");
            this.pWakeAt = vm.getNumber("wakeAt");
            this.pWakeWho = vm.getNumber("wakeWho");
            this.pMedals = vm.getNumber("medals");
            this.pStalls = vm.getNumber("stalls");
            this.pFinale = vm.getNumber("finale");
            this.pWhaleWake = vm.getNumber("whaleWake");
            this.pPracticeStep = vm.getNumber("practiceStep");
            let awakeNames = ["awake0", "awake1", "awake2", "awake3", "awake4", "awake5"];
            for (let i = 0; i < MAX_MUSICIANS; i++) {
                this.pAwake[i] = vm.getNumber(awakeNames[i]);
            }
        }

        if (!this.pack.load(context)) {
            context.log("core: the songs blob failed to load");
        } else {
            context.log("core: song pack loaded, " + (<i64>this.pack.songs.length).toString() + " song(s)"
                + ", " + (<i64>this.pack.dailies.length).toString() + " daily ride(s)");
            this.dailyDate = date("!%Y-%m-%d", time());
            let today = this.pack.dailyFor(this.dailyDate);
            context.log("core: daily " + this.dailyDate + " -> "
                + (today != null ? this.pack.songs[today.songIndex].title : "none"));
            // The routes row reads one packed string: title|bpm|m:ss per song.
            let info = "";
            for (let i = 0; i < this.pack.songs.length; i++) {
                let s = this.pack.songs[i];
                let secs = <i32>Math.round(s.seconds());
                let mmss = (<i64>(secs / 60)).toString() + ":" + (secs % 60 < 10 ? "0" : "") + (<i64>(secs % 60)).toString();
                if (info.length > 0) {
                    info += ";";
                }
                info += s.title + "|" + (<i64>Math.round(s.bpm)).toString() + "|" + mmss;
            }
            if (this.pRoutesInfo != null) {
                this.pRoutesInfo!.value = info;
            }
        }
        this.syncSettings();
        this.song = this.songForRoute(this.routeId);
        this.loadRun();
        this.mix = context.audio("mix1");
        if (this.mix == null) {
            context.log("core: no mix audio asset");
        }
        return true;
    }

    songForRoute(route: i32): Song? {
        let index = route - 1;
        if (index < 0) {
            index = 0;
        }
        if (index >= this.pack.songs.length) {
            index = this.pack.songs.length - 1;
        }
        return index >= 0 ? this.pack.songs[index] : null;
    }

    syncSettings(): void {
        if (this.pLevel != null) {
            this.level = <i32>this.pLevel!.value;
        }
        if (this.pRouteId != null) {
            this.routeId = <i32>this.pRouteId!.value;
        }
        if (this.pAudioOffset != null) {
            this.audioOffsetMs = this.pAudioOffset!.value;
        }
        if (this.pWindow != null) {
            this.windowSetting = <i32>this.pWindow!.value;
        }
        if (this.pNoteSpeed != null) {
            this.noteSpeed = this.pNoteSpeed!.value;
        }
        if (this.pAutopilot != null) {
            this.autopilot = <i32>this.pAutopilot!.value;
        }
        if (this.level < 0) {
            this.level = 0;
        }
        if (this.level > 2) {
            this.level = 2;
        }
        if (this.noteSpeed < 0.5) {
            this.noteSpeed = 0.5;
        }
    }

    loadRun(): void {
        if (this.routeId != this.loadedRoute) {
            this.song = this.songForRoute(this.routeId);
            if (this.ctx != null) {
                // The fallback mix is per route: mix1, mix2, mix3.
                this.mix = this.ctx!.audio("mix" + (<i64>this.routeId).toString());
                if (this.mix == null) {
                    this.ctx!.log("core: no mix asset for route " + (<i64>this.routeId).toString());
                }
            }
        }
        this.loadedLevel = this.level;
        this.loadedRoute = this.routeId;
        this.chart = this.song != null ? this.song!.chartForLevel(this.level) : null;
        if (this.dailyMode && this.pack != null) {
            let today = this.pack.dailyFor(this.dailyDate);
            if (today != null) {
                let dailyChart = today.chartForLevel(this.level);
                if (dailyChart != null) {
                    this.chart = dailyChart;
                }
            }
        }
        this.chordsTotal = 0;
        this.hits = [];
        if (this.chart != null) {
            // Chart notes carry no phrase; recover it from the lead line,
            // whose every tick a chart note shares (the checker proves it).
            let phraseAt: Array<i32> = [];
            let phraseOf: Array<i32> = [];
            this.pitchAtTick = [];
            this.pitchValues = [];
            if (this.song != null) {
                for (let i = 0; i < this.song!.lead.length; i++) {
                    let note = this.song!.lead[i];
                    if (phraseAt.indexOf(note.t) < 0) {
                        phraseAt.push(note.t);
                        phraseOf.push(note.phrase);
                    }
                    // Every chart tick is a lead tick (the checker proves
                    // it): the hit sounds this pitch. Chords sort ascending
                    // and the lane indexes in, keys following pitch.
                    let at2 = this.pitchAtTick.indexOf(note.t);
                    if (at2 < 0) {
                        this.pitchAtTick.push(note.t);
                        this.pitchValues.push([note.pitch]);
                    } else {
                        let arr = this.pitchValues[at2];
                        arr.push(note.pitch);
                        arr.sort();
                    }
                }
            }
            let notes = this.chart!.notes;
            for (let i = 0; i < notes.length; i++) {
                let note = notes[i];
                let at = phraseAt.indexOf(note.t);
                let phrase = at >= 0 ? phraseOf[at] : 0;
                for (let lane = 0; lane < this.chart!.lanes; lane++) {
                    if ((note.laneMask & (1 << lane)) != 0) {
                        let hit = new Hit();
                        hit.t = note.t;
                        hit.len = note.len;
                        hit.lane = lane;
                        hit.phrase = phrase;
                        this.hits.push(hit);
                    }
                }
            }
            // Tag same-tick groups: a multi-bit laneMask (or simultaneous
            // lead notes in virtuoso) expands to a chordSize > 1 group.
            this.chordsTotal = 0;
            this.chordsComplete = 0;
            for (let i = 0; i < this.hits.length; i++) {
                let count = 0;
                for (let j = 0; j < this.hits.length; j++) {
                    if (this.hits[j].t == this.hits[i].t) {
                        count++;
                    }
                }
                this.hits[i].chordSize = count;
                if (count > 1) {
                    let first = true;
                    for (let j = 0; j < i; j++) {
                        if (this.hits[j].t == this.hits[i].t) {
                            first = false;
                            break;
                        }
                    }
                    if (first) {
                        this.chordsTotal++;
                    }
                }
            }
        }
        // Phrase bookkeeping: one slot per distinct phrase in this chart.
        this.phraseIds = [];
        this.phraseTotal = [];
        for (let i = 0; i < this.hits.length; i++) {
            let phrase = this.hits[i].phrase;
            let slot = this.phraseIds.indexOf(phrase);
            if (slot < 0) {
                this.phraseIds.push(phrase);
                this.phraseTotal.push(0);
                slot = this.phraseIds.length - 1;
            }
            this.phraseTotal[slot]++;
        }
        this.phraseHit = [];
        this.phraseDone = [];
        this.phraseForgiven = [];
        this.flourishPitch = [];
        this.flourishAt = [];
        this.answerPitch = [];
        this.answerAt = [];
        this.answerVel = [];
        this.answerLen = [];
        this.lastAnswerTick = -1;
        this.answerLogCount = 0;
        this.answersFired = 0;
        for (let i = 0; i < this.phraseIds.length; i++) {
            this.phraseHit.push(0);
            this.phraseDone.push(false);
            this.phraseForgiven.push(false);
        }
        // Effort thresholds: a musician's wake sits at 55% of the chart notes
        // through their scheduled phrase. Clean play crosses it a little ahead
        // of the old schedule; honest sloppy play still arrives, just later.
        this.wakeEffort = [];
        for (let m = 0; m < this.song!.musicians.length; m++) {
            let upto = this.song!.musicians[m].wakeAtPhrase;
            let notes = 0;
            for (let p = 0; p < upto && p < this.phraseTotal.length; p++) {
                notes += this.phraseTotal[p];
            }
            this.wakeEffort.push(0.55 * <f64>notes);
        }
        this.phraseSeq = 0;
        this.phraseClean = false;
        this.cleanPhrases = 0;
        this.failStreak = 0;
        this.effort = 0;
        this.recentQuality = 0.7;
        this.missStreak = 0;
        this.lastStrokeAt = -10;
        this.momentum = 0.3;
        this.sprintCharge = 0;
        this.sprintLeft = 0;
        this.firstLightReleaseLeft = 0;
        this.firstLightReleaseSeq = 0;
        this.waveSeq = 0;
        this.wavePower = 0;
        this.phrasePower = 0;
        this.waveAt = 0;
        this.phraseAt = 0;
        this.firstLightSeq = 0;
        this.firstLightAt = 0;
        this.duskRelapse = 0;
        this.sigilReadyAnim = 0;
        this.sigilReadyVel = 0;
        this.sigilActiveAnim = 0;
        this.sigilActiveVel = 0;
        this.sigilRelapseAnim = 0;
        this.worldWokenValue = 0;
        this.finalWoken = 0;
        this.wakeSeq = 0;
        this.wakeAt = 0;
        this.wakeWho = -1;
        this.flowStreak = 0;
        this.flowValue = 0;
        for (let i = 0; i < MAX_MUSICIANS; i++) {
            this.awake[i] = false;
        }
        this.nextWakeOrder = 0;
        this.leadDucked = false;
        this.medals = 0;
        this.whaleWakeTick = -1;
        this.progressValue = 0;
        this.runSamples = [];
        this.lastSampleStep = -1;
        this.dawnValue = 0;
        this.groove = 0.3;
        this.timingText = "";
        this.timingUntil = 0;
        this.graceUntil = 0;
        this.gracePending = false;
        this.resumeCountingSeen = false;
        let b = board();
        b.practice = 0;
        b.idlePause = false;
        for (let i = 0; i < 4; i++) {
            b.pressAge[i] = 1;
            b.hitAge[i] = 1;
            b.scoreThread[i] = 0;
        }
        this.clearPointerLanes();
        for (let i = 0; i < 4; i++) {
            this.holdIdx[i] = -1;
        }
        this.holdsDone = 0;
        this.chordsComplete = 0;
        this.publishKnobs();
        if (this.song != null) {
            this.countInSeconds = (2 * this.song!.beatsPerBar * 60) / this.song!.bpm;
        }
        this.judged = 0;
        this.perfect = 0;
        this.great = 0;
        this.good = 0;
        this.misses = 0;
        this.score = 0;
        this.streak = 0;
        this.hitSeq = 0;
        this.lastLane = -1;
        this.lastGrade = 0;
        this.finished = false;
        this.resultLine = "";
        if (!this.audioStarted) {
            this.rawSeconds = -this.countInSeconds;
        }
        board().lanes = this.chart != null ? this.chart!.lanes : 4;
        if (this.ctx != null && this.song != null && this.chart != null) {
            this.ctx!.log("core: " + this.song!.id + " " + this.chart!.name + " " + (<i64>this.chart!.notes.length).toString() + " notes, " + (<i64>this.chart!.lanes).toString() + " lanes");
        }
    }

    ticksPerSecond(): f64 {
        return this.song != null ? (this.song!.bpm * 12) / 60 : 24;
    }

    clockSeconds(): f64 {
        return this.rawSeconds - this.audioOffsetMs / 1000;
    }

    ticksF(): f64 {
        return this.clockSeconds() * this.ticksPerSecond();
    }

    windowMultiplier(): f64 {
        if (this.windowSetting == 1) {
            return 1.35;
        }
        if (this.windowSetting == 2) {
            return 0.7;
        }
        return 1;
    }

    hitWindow(): f64 {
        return 0.135 * this.windowMultiplier();
    }

    resumeGraceActive(): bool {
        return this.runClock < this.graceUntil;
    }

    lateWindow(): f64 {
        // Resume grace extends only the late side: future notes cannot be
        // hit early, but a note already passing as input returns remains
        // recoverable as a good hit instead of instantly becoming a miss.
        return this.hitWindow()
            + (this.resumeGraceActive() ? RESUME_GRACE_SECONDS : 0);
    }

    clearPointerLanes(): void {
        for (let i = 0; i < MAX_POINTERS; i++) {
            this.pointerLanes[i] = -1;
        }
    }

    rememberPointerLane(id: f64, lane: i32): void {
        for (let i = 0; i < MAX_POINTERS; i++) {
            if (this.pointerLanes[i] >= 0 && this.pointerIds[i] == id) {
                this.pointerLanes[i] = lane;
                return;
            }
        }
        for (let i = 0; i < MAX_POINTERS; i++) {
            if (this.pointerLanes[i] < 0) {
                this.pointerIds[i] = id;
                this.pointerLanes[i] = lane;
                return;
            }
        }
    }

    takePointerLane(id: f64): i32 {
        for (let i = 0; i < MAX_POINTERS; i++) {
            if (this.pointerLanes[i] >= 0 && this.pointerIds[i] == id) {
                let lane = this.pointerLanes[i];
                this.pointerLanes[i] = -1;
                return lane;
            }
        }
        return -1;
    }

    lookAheadSeconds(): f64 {
        let base = this.level == 0 ? 2.4 : this.level == 1 ? 2.1 : 1.9;
        return base / this.noteSpeed;
    }

    multiplier(): f64 {
        let tens = <i32>(this.streak / 10);
        let value = 1 + tens;
        return value > 4 ? 4 : value;
    }

    publishKnobs(): void {
        // The sky pad swells with the groove: the world's brightness is
        // audible as well as visible.
        this.knobValues.sky = 0.65 + 0.35 * this.groove;
        for (let i = 0; i < MAX_MUSICIANS; i++) {
            this.knobValues.setMusician(i, this.awake[i]
                ? 0.5 + 0.5 * this.recentQuality : 0.0);
        }
        // Bit per stream: the stream has queued every frame it will decode.
        // The processor uses it to let a finished reader's tail play out
        // instead of blocking the block gate forever.
        let ended: i32 = 0;
        for (let i = 0; i < this.streams.length; i++) {
            if (this.streams[i].ended) ended |= 1 << i;
        }
        this.knobValues.queuedEndMask = ended;
        // Cast percussion rides its own seqs: a wave flourish or chord can
        // never erase a drum hit. The click engines (howto/calibrate, and
        // any click-engine run) publish 0 so the processor stays silent.
        this.knobValues.castSeq = this.clickEngine ? 0 : this.waveSeq;
        this.knobValues.lightSeq = this.clickEngine ? 0 : this.firstLightSeq;
        this.knobValues.releaseSeq = this.clickEngine ? 0 : this.firstLightReleaseSeq;
        this.knobValues.firstLight = this.sprintLeft > 0 ? 1 : 0;
        this.knobValues.remixTail = <f64>Math.max(0, Math.min(1, this.firstLightReleaseLeft / 0.32));
        this.knobs.publish(this.knobValues);
    }

    awakeCount(): i32 {
        let count = 0;
        for (let i = 0; i < MAX_MUSICIANS; i++) {
            if (this.awake[i]) {
                count++;
            }
        }
        return count;
    }

    musicianCount(): i32 {
        return this.song != null ? this.song!.musicians.length : 0;
    }

    // A route counts as finished this visit when any of its levels carries
    // the finish medal (bit 0). Gates the next route's unlock.
    routeFinished(route: i32): bool {
        if (route < 1 || route > 5) {
            return false;
        }
        let base = (route - 1) * 3;
        for (let i = 0; i < 3; i++) {
            if ((<i32>this.bestMedals[base + i] & 1) != 0) {
                return true;
            }
        }
        return false;
    }

    // Bells / citadel Resonance: once the third musician is awake, every
    // cast is stronger and the dawn answers the chorus a little more.
    resonanceActive(): bool {
        return this.awake[2];
    }

    // One central cast function for every Dawnwave: a clean phrase (power 1)
    // or First Light (power 2). While First Light is active, clean-phrase
    // waves keep an intensified 1.5 power so the major cast is never
    // overwritten by a smaller wave a beat later. The world reacts to waveSeq
    // changing and scales its travel, ignition and persistence from
    // wavePower.
    castWave(power: f64, firstLight: bool): void {
        if (this.screen != 4) {
            return;
        }
        let p = power;
        if (this.sprintLeft > 0 && p < 1.5) {
            p = 1.5;
        }
        if (this.resonanceActive()) {
            p += firstLight ? 0.5 : 0.25;
        }
        this.wavePower = p;
        this.phrasePower = p;
        this.waveAt = this.clockSeconds();
        this.waveSeq++;
    }

    // World-woken share: song progress only counts through woken musicians,
    // clean phrases and the living dawn do the rest. Used live and frozen at
    // finish for the results Dawn Portrait.
    computeWorldWoken(): f64 {
        let phraseCount = this.phraseIds.length;
        let cleanShare = phraseCount > 0
            ? <f64>this.cleanPhrases / <f64>phraseCount : 0.0;
        if (cleanShare > 1) cleanShare = 1;
        let mus = this.musicianCount();
        let awakeShare = mus > 0 ? <f64>this.awakeCount() / <f64>mus : 0.0;
        let prog = Math.max(0, Math.min(1, this.progressValue));
        let woke = 0.30 * prog * awakeShare + 0.25 * cleanShare
            + 0.25 * awakeShare + 0.20 * this.dawnValue;
        woke = Math.max(0, Math.min(1, woke));
        return Math.round(woke * 1000) / 10;
    }

    // First Light: the player spends a full meter for four seconds of double
    // points, a major dawn-cast and pinned momentum. Called by Space, the
    // gamepad south press, a tap in the top-right sigil shelf, or the finale
    // fallback when a player never spent it.
    activateFirstLight(automatic: bool): void {
        if (this.screen != 4 || !this.audioStarted || this.finished) {
            return;
        }
        if (this.sprintLeft > 0 || this.sprintCharge < 1.0) {
            return;
        }
        this.sprintCharge = 0;
        this.sprintLeft = 4.0;
        this.firstLightReleaseLeft = 0;
        this.firstLightSeq++;
        this.castWave(2.0, true);
        this.firstLightAt = this.waveAt;
        this.groove = Math.min(1, this.groove + 0.22);
        this.duskRelapse = Math.max(0, this.duskRelapse - 0.2);
        if (this.ctx != null) {
            this.ctx!.log("core: First Light " + (<i64>this.firstLightSeq).toString()
                + (automatic ? " (finale fallback)" : ""));
        }
    }

    // The four-second First Light is the score bonus; its release is a short
    // musical tail that resolves the extra layer back into the earned
    // arrangement on the next 8th subdivision. It is measured on the song
    // clock so pauses freeze it with the chart, and it never changes points,
    // charge or the READY/ACTIVE states.
    beginFirstLightRelease(): void {
        if (this.screen != 4 || this.finished || this.song == null) {
            return;
        }
        let sub = this.beatSeconds() * 0.5;
        if (sub <= 0 || sub > 2.0) {
            sub = 0.25;
        }
        let t = this.clockSeconds();
        let phase = t - Math.floor(t / sub) * sub;
        let tail = sub - phase;
        if (tail < 0.05) {
            tail += sub;
        }
        this.firstLightReleaseLeft = tail;
        this.firstLightReleaseSeq++;
    }

    // If a ready First Light is still unspent when the finale begins (or
    // becomes ready during it), release it so casual players still see the
    // major cast. Before the finale the decision stays the player's.
    maybeAutoFirstLight(): void {
        if (this.screen != 4 || !this.audioStarted || this.finished) {
            return;
        }
        if (this.sprintLeft > 0 || this.sprintCharge < 1.0 || this.song == null) {
            return;
        }
        if (this.latest.counting > 0) {
            return;
        }
        let bars = this.song!.bars;
        let finaleAt = bars > 8 ? 1.0 - 8.0 / <f64>bars : 0.0;
        if (this.progressValue >= finaleAt - 0.0001) {
            this.activateFirstLight(true);
        }
    }

    // A phrase ends when every chart note carrying its number is judged.
    // Clean when at least 80% were hit (the whale's Sustain forgives the
    // phrase's first miss while it is awake). Drives the chorus: clean
    // phrases count up toward wakeAtPhrase and cast a Dawnwave.
    finishPhrase(slot: i32): void {
        if (this.phraseDone[slot]) {
            return;
        }
        this.phraseDone[slot] = true;
        let total = this.phraseTotal[slot];
        let effective = this.phraseHit[slot] + (this.phraseForgiven[slot] ? 1 : 0);
        if (effective > total) {
            effective = total;
        }
        let clean = total > 0 && effective * 5 >= total * 4;
        this.phraseSeq++;
        this.phraseAt = this.clockSeconds();
        this.phraseClean = clean;
        if (clean) {
            this.cleanPhrases++;
            if (this.screen == 4) {
                this.castWave(1.0, false);
                this.groove = Math.min(1, this.groove + (this.resonanceActive() ? 0.05 : 0.03));
            }
        } else if (this.screen == 4) {
            this.duskRelapse = Math.min(0.5, this.duskRelapse + 0.15);
        }
    }

    // Effort wake: a musician joins when accumulated hit quality crosses
    // their threshold — so the chorus answers commitment, not perfection.
    // Once awake they never sleep: a rough patch thins the band through
    // recentQuality but never silences it.
    checkWakes(): void {
        if (this.song == null) {
            return;
        }
        let changed = false;
        for (let i = 0; i < this.song!.musicians.length && i < MAX_MUSICIANS; i++) {
            if (this.awake[i] || i >= this.wakeEffort.length) {
                continue;
            }
            if (this.effort >= this.wakeEffort[i]) {
                this.awake[i] = true;
                this.wakeSeq++;
                this.wakeAt = this.clockSeconds();
                this.wakeWho = i;
                if (i == 1) {
                    // The whale's leap is timed in song ticks from the wake.
                    this.whaleWakeTick = Math.max(0, this.ticksF());
                }
                this.queueFlourish();
                changed = true;
            }
        }
        if (changed) {
            this.publishKnobs();
        }
    }

    // A musician joining is a musical event: a three-note shimmer answers
    // the clean phrase at once (octave and fifth above the next melody
    // note, always consonant), and the stem itself enters at the next bar
    // line — the band joining on the downbeat.
    queueFlourish(): void {
        let pitch = 81.0;
        let seconds = this.clockSeconds();
        // Root it on the next unjudged lead pitch when there is one.
        for (let i = 0; i < this.hits.length; i++) {
            if (!this.hits[i].judged) {
                let at = this.pitchAtTick.indexOf(this.hits[i].t);
                if (at >= 0) {
                    pitch = <f64>this.pitchValues[at][0];
                }
                break;
            }
        }
        for (let k = 0; k < 3; k++) {
            this.flourishPitch.push(pitch + (k == 0 ? 12 : k == 1 ? 19 : 24));
            this.flourishAt.push(seconds + 0.09 * (k + 1));
        }
    }

    fireDueFlourish(): void {
        if (this.flourishAt.length == 0) {
            return;
        }
        let seconds = this.clockSeconds();
        while (this.flourishAt.length > 0 && this.flourishAt[0] <= seconds) {
            let pitch = this.flourishPitch[0];
            this.flourishPitch.splice(0, 1);
            this.flourishAt.splice(0, 1);
            this.fireTrigger(pitch, 0.5, 0.6);
        }
    }

    noteJudged(hit: Hit): void {
        let slot = this.phraseIds.indexOf(hit.phrase);
        if (slot < 0) {
            return;
        }
        if (hit.grade >= 0 && hit.grade <= 2) {
            this.phraseHit[slot]++;
        } else if (hit.grade == 3 && this.awake[1] && !this.phraseForgiven[slot]) {
            // Whale Sustain: one missed note per phrase does not break it.
            this.phraseForgiven[slot] = true;
        }
        // The phrase finishes when all its notes are judged.
        let all = true;
        for (let i = 0; i < this.hits.length; i++) {
            if (this.hits[i].phrase == hit.phrase && !this.hits[i].judged) {
                all = false;
                break;
            }
        }
        if (all) {
            this.finishPhrase(slot);
        }
    }

    // ---- Screen flow (Core is the only writer of `screen`) ----

    screenName(index: i32): string {
        let names = ["title", "routes", "howto", "calibrate", "ride", "pause", "results", "none"];
        return index >= 0 && index < names.length ? names[index] : "title";
    }

    setScreen(next: i32): void {
        if (next == this.screen) {
            return;
        }
        this.screenPrev = this.screen;
        this.screen = next;
        this.fadeT = 0;
        buttons().focus = -1;
        if (this.ctx != null) {
            this.ctx!.log("core: screen " + this.screenName(this.screenPrev)
                + " -> " + this.screenName(next));
        }
    }

    // Daily ride: switch today's precomputed chart set on or off. The daily
    // entry names the route its charts derive from, so the ride plays that
    // route's song, mix and stems.
    toggleDaily(): void {
        let today = this.pack != null ? this.pack.dailyFor(this.dailyDate) : null;
        if (today == null) {
            if (this.ctx != null) {
                this.ctx!.log("core: no daily ride for " + this.dailyDate);
            }
            return;
        }
        this.dailyMode = !this.dailyMode;
        if (this.dailyMode) {
            this.routeId = today.songIndex + 1;
            if (this.pRouteId != null) {
                this.pRouteId!.value = this.routeId;
            }
        }
        this.loadRun();
        if (this.ctx != null) {
            this.ctx!.log("core: daily ride " + (this.dailyMode ? "on" : "off")
                + " " + this.dailyDate + " (route " + (<i64>this.routeId).toString() + ")");
        }
    }

    // A level button picked: the visit's first ride goes through how-to and
    // calibration; later picks ride at once.
    pickLevel(level: i32): void {
        this.level = level;
        if (this.pLevel != null) {
            this.pLevel!.value = level;
        }
        this.flowFromPick = !this.visitedRide;
        if (this.flowFromPick) {
            this.enterHowto();
        } else {
            this.startRide();
        }
    }

    beatSeconds(): f64 {
        return this.song != null ? 60 / this.song!.bpm : 0.5;
    }

    // The title's primary press: straight into First Light on Cruise, no
    // how-to or calibration detour — the payoff is playing.
    wakeSky(): void {
        this.dailyMode = false;
        this.encoreLoop = 0;
        this.routeId = 1;
        this.level = 0;
        if (this.pRouteId != null) {
            this.pRouteId!.value = 1;
        }
        if (this.pLevel != null) {
            this.pLevel!.value = 0;
        }
        this.startRide();
    }

    // A route card picked on the levels screen. Locked routes log and stay.
    pickRoute(route: i32): void {
        if (route >= 2 && route <= 5 && !this.routeFinished(route - 1)) {
            if (this.ctx != null) {
                this.ctx!.log("core: route " + (<i64>route).toString() + " is locked");
            }
            return;
        }
        if (route < 1 || route > 5 || route == this.routeId) {
            return;
        }
        this.dailyMode = false;
        this.routeId = route;
        if (this.pRouteId != null) {
            this.pRouteId!.value = route;
        }
        this.loadRun();
        if (this.ctx != null) {
            this.ctx!.log("core: route " + (<i64>route).toString() + " picked");
        }
    }

    startClickEngine(): void {
        let rate = Audio.processorSampleRate();
        this.audioStarted = true;
        this.audioWait = 0;
        this.hadAudioClock = false;
        this.rawSeconds = -this.countInSeconds;
        this.runClock = 0;
        this.latest = new EngineState();
        this.snapshot.publish(this.latest);
        this.knobValues.click = 1;
        this.knobValues.clickFrames = this.beatSeconds() * Math.max(rate, 1);
        this.knobValues.introFrames = 0;
        this.knobValues.paused = 0;
        this.publishKnobs();
        if (rate == 0) {
            // No audio device: the click track is silent; the run clock still
            // drives the screens.
            this.clickEngine = true;
            this.useFallback = true;
            return;
        }
        let args = new EngineArgs();
        args.knobs = this.knobs;
        args.state = this.snapshot;
        this.clickEngine = true;
        this.clockState = 1;
        this.player = Audio.start(() => new Engine(), args);
        if (this.ctx != null) {
            this.ctx!.log("core: click engine started");
        }
    }

    // Eight notes, one per beat after the count-in, alternating sides — the
    // how-to teaches the side press on the real board.
    makeHowtoHits(): Array<Hit> {
        let list: Array<Hit> = [];
        let pattern = [0, 1, 0, 1, 0, 1, 0, 1];
        for (let i = 0; i < HOWTO_HITS; i++) {
            let hit = new Hit();
            hit.t = i * 12;
            hit.len = 6;
            hit.lane = pattern[i];
            hit.phrase = 0;
            list.push(hit);
        }
        return list;
    }

    enterHowto(): void {
        this.stopEngine();
        this.clickEngine = false;
        this.useFallback = false;
        this.audioStarted = false;
        this.hits = this.makeHowtoHits();
        this.chordsTotal = 0;
        this.chordsComplete = 0;
        this.judged = 0;
        this.perfect = 0;
        this.great = 0;
        this.good = 0;
        this.misses = 0;
        this.score = 0;
        this.streak = 0;
        this.hitSeq = 0;
        this.finished = false;
        this.countInSeconds = 2 * 4 * this.beatSeconds(); // two bars of clicks
        board().lanes = 2;
        this.startClickEngine();
        this.setScreen(2);
    }

    finishHowto(): void {
        if (this.flowFromPick) {
            this.enterCalibrate();
        } else {
            this.stopEngine();
            this.clickEngine = false;
            this.audioStarted = false;
            this.setScreen(1);
        }
    }

    enterCalibrate(): void {
        if (!this.clickEngine) {
            this.stopEngine();
            this.audioStarted = false;
            this.startClickEngine();
        }
        this.setScreen(3);
    }

    finishCalibrate(): void {
        if (this.flowFromPick) {
            this.startRide();
        } else {
            this.stopEngine();
            this.clickEngine = false;
            this.audioStarted = false;
            this.setScreen(1);
        }
    }

    bumpOffset(step: i32): void {
        this.audioOffsetMs += step * OFFSET_STEP_MS;
        if (this.audioOffsetMs < OFFSET_MIN_MS) {
            this.audioOffsetMs = OFFSET_MIN_MS;
        }
        if (this.audioOffsetMs > OFFSET_MAX_MS) {
            this.audioOffsetMs = OFFSET_MAX_MS;
        }
        if (this.pAudioOffset != null) {
            this.pAudioOffset!.value = this.audioOffsetMs;
        }
    }

    startRide(): void {
        this.visitedRide = true;
        this.flowFromPick = false;
        this.stopEngine();
        this.clickEngine = false;
        this.useFallback = false;
        this.audioStarted = false;
        this.loadRun();
        this.knobValues.click = 0;
        this.publishKnobs();
        if (this.level < 2 && !this.playedPads) {
            // First ride: the road waits on two real strokes before the
            // count-in — the pads teach the press before the chart starts.
            board().practice = 1;
            board().clear();
            this.knobValues.paused = 0;
            this.setScreen(4);
            return;
        }
        this.beginAudio();
        this.setScreen(4);
    }

    pauseRide(): void {
        if (this.screen != 4) {
            return;
        }
        if (board().practice > 0) {
            // Practice "pause" means back out to routes.
            this.quitToLevels();
            return;
        }
        for (let i = 0; i < 4; i++) {
            this.holdIdx[i] = -1;
        }
        this.knobValues.paused = 1;
        this.publishKnobs();
        if (this.sound != null) {
            this.sound!.pause();
        }
        this.setScreen(5);
    }

    resumeRide(): void {
        // Give the engine the beat length so its resume count-in clicks land
        // on beats; the stems stay frozen for one bar inside the processor.
        let rate = Audio.processorSampleRate();
        if (rate > 0) {
            this.knobValues.clickFrames = this.beatSeconds() * rate;
        }
        this.knobValues.paused = 0;
        this.publishKnobs();
        this.gracePending = true;
        this.resumeCountingSeen = false;
        this.missStreak = 0;
        this.lastStrokeAt = this.runClock;
        board().idlePause = false;
        if (this.useFallback) {
            if (this.sound == null) {
                this.startFallbackMix();
            } else {
                // Pause preserved the position; seeking again would only risk
                // a host rejecting an otherwise correct paused sound.
                this.sound!.resume();
            }
        }
        this.setScreen(4);
    }

    // Encore: play the same chart again with the score and streak carried over
    // (the audio clock is fixed-BPM, so the song loops at its tempo rather than
    // speeding up; each encore is a fresh pass on the same chart).
    startEncore(): void {
        if (!this.finished) {
            return;
        }
        this.encoreLoop++;
        let keepScore = this.score;
        let keepStreak = this.streak;
        this.stopEngine();
        this.clickEngine = false;
        this.useFallback = false;
        this.audioStarted = false;
        this.loadRun();
        this.score = keepScore;
        this.streak = keepStreak;
        this.knobValues.click = 0;
        this.knobValues.paused = 0;
        this.publishKnobs();
        this.beginAudio();
        this.setScreen(4);
    }

    restartRide(): void {
        this.stopEngine();
        this.clickEngine = false;
        this.useFallback = false;
        this.audioStarted = false;
        this.loadRun();
        this.knobValues.click = 0;
        this.knobValues.paused = 0;
        this.publishKnobs();
        this.beginAudio();
        this.setScreen(4);
    }

    quitToLevels(): void {
        this.encoreLoop = 0;
        this.stopEngine();
        this.clickEngine = false;
        this.useFallback = false;
        this.audioStarted = false;
        this.loadRun();
        this.setScreen(1);
    }

    goBack(): void {
        if (this.screen == 4) {
            this.pauseRide();
        } else if (this.screen == 5) {
            this.resumeRide();
        } else if (this.screen == 2) {
            this.finishHowto();
        } else if (this.screen == 3) {
            this.finishCalibrate();
        } else if (this.screen == 6 || this.screen == 1) {
            if (this.screen == 6) {
                this.quitToLevels();
            } else {
                this.setScreen(0);
            }
        }
    }

    // The button rects for the current screen, recomputed at input time:
    // the drawn list can be stale when frames advance without a repaint.
    freshButtons(): ButtonList {
        let w = this.width > 0 ? this.width : 390;
        let h = this.height > 0 ? this.height : 844;
        return buttonsFor(this.screen, w, h, this.seenKeypad || this.seenGamepad, this.routeFinished(1), this.routeFinished(2), this.routeFinished(3), this.routeFinished(4));
    }

    activateFocused(): void {
        let list = this.freshButtons();
        if (list.focus >= 0 && list.focus < list.count && list.enabled[list.focus]) {
            this.activate(list.id[list.focus]);
        }
    }

    activate(id: i32): void {
        if (id == BTN_ROUTE1) {
            this.pickRoute(1);
        } else if (id == BTN_ROUTE2) {
            this.pickRoute(2);
        } else if (id == BTN_ROUTE3) {
            this.pickRoute(3);
        } else if (id == BTN_ROUTE4) {
            this.pickRoute(4);
        } else if (id == BTN_ROUTE5) {
            this.pickRoute(5);
        } else if (id == BTN_CRUISE) {
            this.pickLevel(0);
        } else if (id == BTN_RHYTHM) {
            this.pickLevel(1);
        } else if (id == BTN_VIRTUOSO) {
            this.pickLevel(2);
        } else if (id == BTN_HOWTO) {
            this.flowFromPick = false;
            this.enterHowto();
        } else if (id == BTN_DAILY) {
            this.toggleDaily();
        } else if (id == BTN_SYNC) {
            this.flowFromPick = false;
            this.enterCalibrate();
        } else if (id == BTN_SKIP) {
            this.finishHowto();
        } else if (id == BTN_MINUS) {
            this.bumpOffset(-1);
        } else if (id == BTN_PLUS) {
            this.bumpOffset(1);
        } else if (id == BTN_DONE) {
            this.finishCalibrate();
        } else if (id == BTN_PAUSE) {
            this.pauseRide();
        } else if (id == BTN_RESUME) {
            this.resumeRide();
        } else if (id == BTN_ENCORE) {
            this.startEncore();
        } else if (id == BTN_RESTART || id == BTN_AGAIN) {
            if (this.finished && this.runClock - this.finishedAt <= 0.8) {
                return;
            }
            this.encoreLoop = 0;
            this.restartRide();
        } else if (id == BTN_WAKE) {
            this.wakeSky();
        } else if (id == BTN_QUIT || id == BTN_LEVELS) {
            if (this.screen == 0) {
                // "Choose route" on the title: just open the routes screen.
                this.setScreen(1);
            } else {
                this.quitToLevels();
            }
        }
    }

    beginAudio(): void {
        if (this.audioStarted) {
            return;
        }
        this.audioStarted = true;
        this.audioWait = 0;
        this.hadAudioClock = false;
        this.rawSeconds = -this.countInSeconds;
        this.runClock = 0;
        this.clockState = 1;
        this.latest = new EngineState();
        this.snapshot.publish(this.latest);
        this.knobValues.click = 0;
        this.knobValues.paused = 0;
        // A previous run's last lead trigger must not replay on engine start.
        this.knobValues.seqA = 0;
        this.knobValues.pitchA = 0;
        this.knobValues.seqB = 0;
        this.knobValues.pitchB = 0;
        // Same for the percussion seqs and the opening-bridge marker.
        this.knobValues.leftSeq = 0;
        this.knobValues.rightSeq = 0;
        this.knobValues.leftVel = 0;
        this.knobValues.rightVel = 0;
        this.knobValues.releaseSeq = 0;
        this.knobValues.firstLight = 0;
        this.knobValues.remixTail = 0;
        this.knobValues.answerSeq = 0;
        this.knobValues.answerPitch = 0;
        this.knobValues.answerVel = 0;
        this.knobValues.answerLen = 0;
        this.knobValues.bridgeStart = 0;
        this.publishKnobs();
        if (this.song == null || this.song!.stems.length == 0
            || Audio.processorSampleRate() == 0) {
            this.useFallback = true;
            this.startFallbackMix();
            return;
        }
        this.startEngine();
    }

    // One AudioStream per stem at the processor's rate, then one Engine with
    // every reader. Runs async; if any stream never resolves, the
    // sampleRate-stays-0 timeout in updateClock falls back to the mix.
    async startEngine(): Promise<void> {
        let rate = Audio.processorSampleRate();
        let channels = Audio.processorChannels();
        let args = new EngineArgs();
        for (let i = 0; i < this.song!.stems.length && i < MAX_STEM_SLOTS; i++) {
            let name = this.song!.stems[i].name;
            // The lead is no longer a stem: the synth plays it live.
            if (name.length >= 5 && name.substring(name.length - 5) == "_lead") {
                continue;
            }
            let source = this.ctx != null ? this.ctx!.audio(name) : null;
            if (source == null) {
                if (this.ctx != null) {
                    this.ctx!.log("core: no audio asset " + name);
                }
                continue;
            }
            let stream = await source!.stream(rate, channels, 1.0);
            this.streams.push(stream);
            args.readers.push(stream.reader);
        }
        if (args.readers.length == 0) {
            this.useFallback = true;
            this.startFallbackMix();
            return;
        }
        this.knobValues.barFrames =
            (this.song!.beatsPerBar * 60 / this.song!.bpm) * rate;
        this.knobValues.voice = this.routeId == 2 ? 1 : this.routeId == 3 ? 2 : 0;
        // The count-in's eight clicks are synthesised in the processor on the
        // consumed-frame clock — the old lead stem carried them before.
        this.knobValues.clickFrames = this.beatSeconds() * rate;
        this.knobValues.introFrames = this.countInSeconds * rate;
        // Route 1 only: the frame the opening groove may start — the end of
        // the count-in plus the stem decode lead-in, on the consumed clock.
        this.knobValues.bridgeStart = this.routeId == 1
            ? (this.countInSeconds + DECODE_DELAY) * rate : 0;
        this.publishKnobs();
        args.knobs = this.knobs;
        args.state = this.snapshot;
        this.player = Audio.start(() => new Engine(), args);
        if (this.ctx != null) {
            this.ctx!.log("core: engine started, " + (<i64>args.readers.length).toString() + " stem(s)");
        }
    }

    startFallbackMix(): void {
        this.clockState = 2;
        if (this.mix != null && this.sound == null) {
            this.sound = Audio.play(this.mix!);
            this.fallbackSoundClock = this.sound != null && this.seekFallbackSound();
            if (this.ctx != null) {
                this.ctx!.log(this.sound != null ? "core: fallback mix playing" : "core: mix did not play (silent build)");
            }
        }
    }

    seekFallbackSound(): bool {
        if (this.sound == null) {
            return false;
        }
        // The fallback mix clock counts the count-in as time zero, exactly as
        // updateClock does. AudioSound supports pause/resume/seek, so pausing
        // can be a real pause rather than a restart. A fresh sound already
        // starts at zero; a mid-song fallback must actually seek there, and
        // if the host refuses we fall back to frame time rather than trusting
        // a clock playing from the wrong place.
        let target = this.rawSeconds + this.countInSeconds;
        if (target <= 0.001) {
            return true;
        }
        return this.sound!.seek(target);
    }

    stopEngine(): void {
        if (this.player != null) {
            this.player!.stop();
            this.player = null;
        }
        for (let i = 0; i < this.streams.length; i++) {
            this.streams[i].release();
        }
        this.streams = [];
        if (this.sound != null) {
            this.sound!.stop();
            this.sound = null;
        }
        this.latest = new EngineState();
        this.useFallback = false;
        this.hadAudioClock = false;
        this.fallbackSoundClock = false;
        this.audioWait = 0;
        this.lastSongFrames = -1;
        this.stallTime = 0;
    }

    updateClock(seconds: f64): void {
        // Startup race: the fallback mix fired while the stems were still
        // decoding, then the engine came alive. Without this branch both
        // play together. Only recover when the engine had never rendered
        // (hadAudioClock false): a mid-song stall keeps the fallback.
        if (this.useFallback && !this.hadAudioClock && !this.clickEngine && this.player != null) {
            this.snapshot.latestInto(this.latest);
            if (this.latest.sampleRate > 0 && this.latest.songFrames > 0) {
                if (this.sound != null) {
                    this.sound!.stop();
                    this.sound = null;
                }
                this.useFallback = false;
                this.stallTime = 0;
                if (this.ctx != null) {
                    this.ctx!.log("core: engine alive after fallback, mix stopped");
                }
            }
        }
        if (!this.useFallback) {
            this.snapshot.latestInto(this.latest);
            if (this.player != null && this.player!.failed != null) {
                this.useFallback = true;
            } else if (this.latest.state == 2) {
                this.useFallback = true;
            } else if (this.latest.ended > 0 && !this.clickEngine
                && this.knobValues.paused <= 0) {
                // Stems ended: the clock keeps walking on frame time so a run
                // reaches results even when the last stem stops short.
                this.rawSeconds += seconds;
                return;
            } else if (this.latest.sampleRate > 0) {
                // The clock is the frames the mix actually consumed, minus the
                // count-in the stems carry and the measured decode lead-in.
                // The click engine's clicks are exact — no decode lead-in.
                this.rawSeconds = this.latest.songFrames / this.latest.sampleRate
                    - this.countInSeconds - (this.clickEngine ? 0 : DECODE_DELAY);
                this.clockState = 1;
                this.audioWait = 0;
                // Watchdog: a processor that inits but never renders (no audio
                // device, dead worklet) reports a rate but freezes the clock.
                // Pausing freezes songFrames on purpose — do not count it.
                if (this.latest.songFrames == this.lastSongFrames
                    && this.latest.ended == 0 && !this.finished
                    && this.knobValues.paused <= 0 && !this.clickEngine
                    && this.latest.counting <= 0) {
                    this.stallTime += seconds;
                    if (this.stallTime > 1.0) {
                        this.useFallback = true;
                        this.hadAudioClock = this.latest.songFrames > 0;
                        this.startFallbackMix();
                    }
                } else {
                    this.stallTime = 0;
                    this.lastSongFrames = this.latest.songFrames;
                    this.hadAudioClock = true;
                }
                return;
            } else {
                this.audioWait += seconds;
                if (this.audioWait < 2.0) {
                    return;
                }
                this.useFallback = true;
            }
            this.startFallbackMix();
        }
        this.clockState = 2;
        // sound.time() is the clock when the mix actually plays and is known
        // to be at the right position. With no audio engine — or a host that
        // refused a mid-song seek — advance by frame time instead. Either way
        // the paused mix must pause the chart too.
        let mixTime = 0.0;
        if (this.fallbackSoundClock && this.sound != null) {
            mixTime = this.sound!.time();
        }
        if (mixTime > 0) {
            this.rawSeconds = mixTime - this.countInSeconds;
        } else if (this.knobValues.paused <= 0) {
            this.rawSeconds += seconds;
        }
    }

    judge(hit: Hit, grade: i32): void {
        if (hit.judged) {
            return;
        }
        hit.judged = true;
        hit.grade = grade;
        this.judged++;
        if (grade == 0) {
            this.perfect++;
            this.streak++;
        } else if (grade == 1) {
            this.great++;
            this.streak++;
        } else if (grade == 2) {
            this.good++;
            this.streak++;
        } else {
            this.misses++;
            this.streak = 0;
        }
        // Pedalling: hits push the ride faster, misses bleed speed.
        this.momentum += grade == 0 ? 0.05 : grade == 1 ? 0.035 : grade == 2 ? 0.02 : -0.10;
        // The groove follows the same strokes with a longer memory: it is
        // the signal the dawn, ring and pad ride on. Strokes fill it faster
        // than the idle seeps it away, so steady play climbs and misses cut.
        this.groove += grade == 0 ? 0.07 : grade == 1 ? 0.05 : grade == 2 ? 0.025 : -0.12;
        this.groove = Math.max(0, Math.min(1, this.groove));
        if (this.momentum > 1.35) {
            this.momentum = 1.35;
        }
        if (this.momentum < 0.15) {
            this.momentum = 0.15;
        }
        // First Light charges from accurate play and holds at READY until
        // the player spends it (Space / south / sigil tap). Flock Tailwind
        // wakes at musician 0 and speeds the charge from perfect/great hits.
        if (this.sprintLeft <= 0) {
            let gain = grade == 0 ? 0.08 : grade == 1 ? 0.03 : 0.0;
            if (gain > 0 && this.awake[0]) {
                gain *= 1.35;
            }
            this.sprintCharge += gain;
            if (this.sprintCharge > 1.0) {
                this.sprintCharge = 1.0;
            }
        }
        if (grade == 3 && this.screen == 4) {
            this.duskRelapse = Math.min(0.5, this.duskRelapse + 0.07);
        }
        if (grade <= 2) {
            this.flowStreak++;
        } else {
            this.flowStreak = 0;
        }
        let points = grade == 0 ? 100 : grade == 1 ? 70 : grade == 2 ? 40 : 0;
        points *= this.sprintLeft > 0 ? 2 : 1;
        if (this.flowValue > 0.5) {
            points = <i32>(<f64>points * 1.5);
        }
        this.score += points * this.multiplier();
        this.hitSeq++;
        this.lastLane = hit.lane;
        this.lastGrade = grade;
        if (this.screen == 2) {
            // How-to graduation: six hits in a row, or the loop played out.
            this.howtoJudged++;
            if (grade <= 2) {
                this.howtoStreak++;
            } else {
                this.howtoStreak = 0;
            }
        }
        // Effort chorus: hits add quality-weighted effort and it is never
        // removed; the running quality average swells or thins the awake
        // musicians but never silences them.
        let quality = grade == 0 ? 1.0 : grade == 1 ? 0.85 : grade == 2 ? 0.6 : 0.0;
        this.effort += quality;
        this.recentQuality = this.recentQuality * 0.78 + quality * 0.22;
        this.missStreak = grade <= 2 ? 0 : this.missStreak + 1;
        this.checkWakes();
        // The lead is the player's instrument: a hit sounds its pitch now.
        // Perfect rings full, lesser grades softer; a miss is simply silence
        // where the melody should be.
        if (grade <= 2) {
            if (hit.lane >= 0 && hit.lane < 4) {
                board().hitAge[hit.lane] = 0;
            }
            // A judged stroke joins the scarf's staff: newest first, the
            // chord's lanes each take a slot in judge order.
            let tb = board();
            for (let j = 3; j > 0; j--) {
                tb.scoreThread[j] = tb.scoreThread[j - 1];
            }
            tb.scoreThread[0] = <f32>(1 + (tb.lanes == 2 ? hit.lane * 2 : hit.lane));
            this.fireLead(hit, grade);
        }
        this.noteJudged(hit);
        if (grade <= 2) {
            this.scheduleAnswer(hit);
        }
    }

    // Nearest A-minor-pentatonic pitch (A C D E G) shifted by scale steps.
    // Keeps every band answer consonant with the First Light lead without
    // needing a second copy of the chart or a second gameplay clock.
    pentaShift(pitch: i32, steps: i32): i32 {
        let semis = [0, 3, 5, 7, 10];
        let base = 57; // A3
        var degree = 0;
        var best = 999.0;
        for (let n = -5; n < 45; n++) {
            let oct = <i32>Math.floor(<f64>n / 5.0);
            let idx = n - oct * 5;
            let val = base + oct * 12 + semis[idx];
            let d = Math.abs(<f64>(val - pitch));
            if (d < best) {
                best = d;
                degree = n;
            }
        }
        let nd = degree + steps;
        let oct2 = <i32>Math.floor(<f64>nd / 5.0);
        let idx2 = nd - oct2 * 5;
        return base + oct2 * 12 + semis[idx2];
    }

    // A short answering motif in the gap after a hit: two soft pentatonic
    // notes, three and slightly brighter while First Light is spent, but only
    // when the gap can hold them before the next chart note. Never called for
    // a miss, so a missed melody note leaves a hole nobody fills.
    scheduleAnswer(hit: Hit): void {
        if (this.screen != 4 || this.finished || this.useFallback || this.clickEngine) {
            return;
        }
        if (hit.t == this.lastAnswerTick) {
            return;
        }
        if (!this.awake[0] && !this.awake[1] && !this.awake[2]) {
            return;
        }
        let nextT = -1;
        for (let i = 0; i < this.hits.length; i++) {
            let h = this.hits[i];
            if (h.t > hit.t && (nextT < 0 || h.t < nextT)) {
                nextT = h.t;
            }
        }
        if (nextT < 0) {
            return;
        }
        let tps = this.ticksPerSecond();
        let endT = hit.t + (hit.len > 0 ? hit.len : 0);
        let gap = (<f64>nextT - <f64>endT) / tps;
        if (gap < 0.26) {
            return;
        }
        let active = this.sprintLeft > 0;
        let start = Math.max(this.clockSeconds() + 0.05, <f64>endT / tps + 0.03);
        let nextS = <f64>nextT / tps;
        var count = active && gap >= 0.42 ? 3 : 2;
        let spacing = active ? 0.15 : 0.18;
        // Fit the last note's start in the rest with a little air before the
        // next chart note; a single note is still an answer.
        while (count > 1 && start + spacing * <f64>(count - 1) > nextS - 0.07) {
            count -= 1;
        }
        if (start + spacing * <f64>(count - 1) > nextS - 0.06) {
            return;
        }
        let basePitch = this.pitchForHit(hit);
        for (let k = 0; k < count; k++) {
            let step = k == 0 ? -1 : k == 1 ? -2 : -3;
            let p = this.pentaShift(basePitch, step);
            let v = k == 0 ? (active ? 0.46 : 0.32) : k == 1 ? (active ? 0.40 : 0.28) : 0.36;
            this.answerPitch.push(<f64>p);
            this.answerAt.push(start + spacing * <f64>(k));
            this.answerVel.push(v);
            this.answerLen.push(spacing * 0.85);
        }
        this.lastAnswerTick = hit.t;
        if (this.ctx != null && this.answerLogCount < 8) {
            this.answerLogCount++;
            this.ctx!.log("core: band answer " + (<i64>count).toString()
                + " note(s) after tick " + (<i64>hit.t).toString());
        }
    }

    fireDueAnswers(): void {
        if (this.answerAt.length == 0) {
            return;
        }
        let seconds = this.clockSeconds();
        while (this.answerAt.length > 0 && this.answerAt[0] <= seconds) {
            let pitch = this.answerPitch[0];
            let vel = this.answerVel[0];
            let len = this.answerLen[0];
            this.answerPitch.splice(0, 1);
            this.answerAt.splice(0, 1);
            this.answerVel.splice(0, 1);
            this.answerLen.splice(0, 1);
            this.knobValues.answerSeq++;
            this.knobValues.answerPitch = pitch;
            this.knobValues.answerVel = vel;
            this.knobValues.answerLen = len;
            this.answersFired++;
            this.knobs.publish(this.knobValues);
        }
    }

    pitchForHit(hit: Hit): i32 {
        let pitch = 69;
        let at = this.pitchAtTick.indexOf(hit.t);
        if (at >= 0) {
            let arr = this.pitchValues[at];
            pitch = arr[<i32>Math.min(<f64>hit.lane, <f64>(arr.length - 1))];
        }
        return pitch;
    }

    // A pitched one-shot bell (music/audio/bellNN.mp3): the practice strokes
    // and the fallback/click paths where no processor plays the lead live.
    playBell(pitch: i32, velocity: f64): void {
        if (this.ctx == null) {
            return;
        }
        let source = this.ctx!.audio("bell" + (<i64>pitch).toString());
        if (source != null) {
            let s = Audio.play(source!);
            if (s != null) {
                s!.volume = velocity;
            }
        }
    }

    fireLead(hit: Hit, grade: i32): void {
        let pitch = this.pitchForHit(hit);
        let vel = grade == 0 ? 1.0 : grade == 1 ? 0.85 : 0.68;
        if (this.useFallback || this.clickEngine) {
            // No processor: the premixed track carries no lead, so the bell
            // one-shots answer the stroke instead.
            this.playBell(pitch, vel);
            return;
        }
        // The judged stroke is also a drum hit: low lanes strike the low
        // drum, high lanes the rim, at the lead's own velocity. A miss never
        // reaches here, so a miss is not a player stroke.
        if (hit.lane * 2 < board().lanes) {
            this.knobValues.leftSeq++;
            this.knobValues.leftVel = vel;
        } else {
            this.knobValues.rightSeq++;
            this.knobValues.rightVel = vel;
        }
        let lenSec = Math.max(0.2, <f64>hit.len / this.ticksPerSecond());
        this.fireTrigger(<f64>pitch, vel, lenSec);
        // Spent First Light varies the player's articulation: perfect strokes
        // carry a quiet, short octave shimmer only while the bonus is active.
        // The same phrase with the meter saved stays the dry single bell.
        if (this.sprintLeft > 0 && grade == 0) {
            this.fireTrigger(<f64>pitch + 12.0, vel * 0.30, lenSec * 0.5);
        }
    }

    fireTrigger(pitch: f64, vel: f64, lenSec: f64): void {
        this.trigSeq++;
        this.trigSlot = 1 - this.trigSlot;
        if (this.trigSlot == 0) {
            this.knobValues.seqA = this.trigSeq;
            this.knobValues.pitchA = pitch;
            this.knobValues.velA = vel;
            this.knobValues.lenA = lenSec;
        } else {
            this.knobValues.seqB = this.trigSeq;
            this.knobValues.pitchB = pitch;
            this.knobValues.velB = vel;
            this.knobValues.lenB = lenSec;
        }
        this.knobs.publish(this.knobValues);
    }

    gradeForDelta(delta: f64): i32 {
        let mult = this.windowMultiplier();
        return delta <= 0.045 * mult ? 0 : delta <= 0.09 * mult ? 1 : 2;
    }

    // ---- Chord judging (contract 3: both lanes within 60 ms) ----
    //
    // A chord lane press is *pending*, not judged on its own: the lane
    // claims its hit with pressAt/pressDelta and waits for its partners.
    // When the last lane lands within CHORD_WINDOW_SECONDS of the first
    // press, the whole chord is judged once per lane at the pair grade —
    // the grade of the worst (largest |delta|) lane press, so a chord is
    // only as tight as its loosest stroke. Holds work per lane as usual:
    // each long lane of a judged chord registers its tail.
    //
    // If the window lapses first (resolveStaleChords), the chord resolves
    // incomplete, deliberately non-punitively (floor-is-a-ride): lanes that
    // were pressed bank partial credit capped at good — never the full
    // per-lane grade a single would have earned — and lanes never pressed
    // miss normally. A lone press therefore cannot silently score as a
    // single, and nothing is taken away beyond the chord bonus itself.

    // Judge every lane of the same-tick group at `tick` once. In partial
    // mode pressed lanes settle at good and unpressed lanes miss.
    settleChordGroup(tick: i32, grade: i32, partial: bool): void {
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            if (hit.t != tick || hit.judged) {
                continue;
            }
            let laneGrade = partial ? (hit.pressAt >= 0 ? 2 : 3) : grade;
            this.judge(hit, laneGrade);
            if (laneGrade <= 2 && hit.len >= 12 && hit.lane >= 0 && hit.lane < 4) {
                this.holdIdx[hit.lane] = i;
            }
        }
    }

    // Incomplete chords whose 60 ms window (or the note window) has lapsed:
    // pressed lanes take partial credit, unpressed lanes miss. Runs before
    // judgeMisses so a pending lane is never missed out from under its own
    // chord, and at the top of press() so a partner arriving after the
    // window cannot retroactively complete the chord.
    resolveStaleChords(): void {
        let seconds = this.clockSeconds();
        let lateWindow = this.lateWindow();
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            if (hit.judged || hit.chordSize <= 1 || hit.pressAt < 0) {
                continue;
            }
            let earliest = hit.pressAt;
            for (let j = 0; j < this.hits.length; j++) {
                let other = this.hits[j];
                if (other.t == hit.t && !other.judged && other.pressAt >= 0
                    && other.pressAt < earliest) {
                    earliest = other.pressAt;
                }
            }
            let hitTime = hit.t / this.ticksPerSecond();
            if (seconds - earliest > CHORD_WINDOW_SECONDS
                || seconds > hitTime + lateWindow) {
                if (this.ctx != null) {
                    this.ctx!.log("core: chord incomplete at tick "
                        + (<i64>hit.t).toString() + " (partial credit, unpressed lanes miss)");
                }
                this.settleChordGroup(hit.t, 3, true);
            }
        }
    }

    press(lane: i32): void {
        if (this.finished) {
            return;
        }
        if (this.screen == 4 && this.latest.counting > 0) {
            return; // the count-in owns the road; pads answer after it
        }
        if (lane >= 0 && lane < 4 && (this.screen == 4 || this.screen == 2)) {
            board().pressAge[lane] = 0;
        }
        let b = board();
        if (b.practice > 0) {
            // Practice gating: only the lit side counts; the wrong pad
            // presses but does not advance. Two correct strokes start the
            // real count-in at score 0.
            if (lane != b.practice - 1) {
                return;
            }
            b.hitAge[lane] = 0;
            this.playBell(lane == 0 ? 69 : 76, 1.0);
            if (b.practice == 1) {
                b.practice = 2;
                return;
            }
            b.practice = 0;
            this.playedPads = true;
            this.beginAudio();
            return;
        }
        this.lastStrokeAt = this.runClock;
        // A new stroke in a lane means the previous key was released: settle
        // any hold tail first (it may still earn its bonus near the end).
        this.releaseLane(lane);
        this.resolveStaleChords();
        let seconds = this.clockSeconds();
        let window = this.hitWindow();
        let lateWindow = this.lateWindow();
        let best: Hit? = null;
        let bestIndex = -1;
        let bestDelta = 1000.0;
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            // pressAt >= 0: a chord lane already claimed, awaiting partners.
            if (hit.judged || hit.lane != lane || hit.pressAt >= 0) {
                continue;
            }
            let hitTime = hit.t / this.ticksPerSecond();
            let signed = seconds - hitTime;
            let delta = Math.abs(signed);
            let hittable = delta <= window
                || (signed > window && signed <= lateWindow);
            if (hittable && delta < bestDelta) {
                best = hit;
                bestIndex = i;
                bestDelta = delta;
            }
        }
        if (best == null) {
            // Nothing in the window: say why the stroke fell silent — the
            // wrong side when the other lane held a hittable note, else the
            // ring is still empty.
            let otherSide = false;
            for (let i = 0; i < this.hits.length; i++) {
                let hit = this.hits[i];
                if (hit.judged || hit.lane == lane || hit.pressAt >= 0) {
                    continue;
                }
                let d = Math.abs(seconds - hit.t / this.ticksPerSecond());
                if (d <= window) {
                    otherSide = true;
                    break;
                }
            }
            this.timingText = otherSide ? "Other side" : "Wait for the ring";
            this.timingUntil = this.runClock + 0.40;
            return;
        }
        if (best!.chordSize > 1) {
            // Claim this lane pending; judge only when the group completes
            // (handled below) or lapses (resolveStaleChords).
            best!.pressAt = seconds;
            best!.pressDelta = bestDelta;
            let tick = best!.t;
            let allPressed = true;
            let worstDelta = 0.0;
            let worstSigned = 0.0;
            for (let i = 0; i < this.hits.length; i++) {
                let hit = this.hits[i];
                if (hit.t != tick || hit.judged) {
                    continue;
                }
                if (hit.pressAt < 0) {
                    allPressed = false;
                }
                if (hit.pressDelta > worstDelta) {
                    worstDelta = hit.pressDelta;
                    worstSigned = hit.pressAt - tick / this.ticksPerSecond();
                }
            }
            if (!allPressed) {
                return;
            }
            // All lanes landed (resolveStaleChords above guarantees the
            // spread is within the chord window): grade from the pair.
            let grade = this.gradeForDelta(worstDelta);
            if (grade == 2) {
                this.timingText = worstSigned < 0 ? "early" : "late";
                this.timingUntil = this.runClock + 0.7;
            }
            this.chordsComplete++;
            if (this.ctx != null) {
                this.ctx!.log("core: chord complete at tick " + (<i64>tick).toString()
                    + " grade " + (<i64>grade).toString());
            }
            this.settleChordGroup(tick, grade, false);
            return;
        }
        let grade = this.gradeForDelta(bestDelta);
        if (grade == 2) {
            // The near-miss teaches the pocket: name the side of the beat the
            // stroke fell on while it is still on screen.
            let signed = seconds - best!.t / this.ticksPerSecond();
            this.timingText = signed < 0 ? "early" : "late";
            this.timingUntil = this.runClock + 0.7;
        }
        this.judge(best!, grade);
        // One beat or longer carries a tail; hold it to the release point.
        if (best!.len >= 12) {
            this.holdIdx[lane] = bestIndex;
        }
    }

    releaseLane(lane: i32): void {
        if (lane < 0 || lane >= 4) {
            return;
        }
        let idx = this.holdIdx[lane];
        if (idx < 0) {
            return;
        }
        this.holdIdx[lane] = -1;
        if (this.screen != 4 || this.finished) {
            return;
        }
        let hit = this.hits[idx];
        let end = (hit.t + hit.len) / this.ticksPerSecond();
        let good = 0.135 * this.windowMultiplier();
        if (this.clockSeconds() >= end - good) {
            this.completeHold(hit);
        }
    }

    // Held through the release point (or the key stayed down past it).
    completeHold(hit: Hit): void {
        this.holdsDone++;
        this.score += 50 * this.multiplier();
        this.groove = Math.min(1, this.groove + 0.03);
        this.momentum = Math.min(1.35, this.momentum + 0.01);
        this.effort += 0.2;
        this.checkWakes();
    }

    completeDueHolds(): void {
        let seconds = this.clockSeconds();
        for (let lane = 0; lane < 4; lane++) {
            let idx = this.holdIdx[lane];
            if (idx < 0) {
                continue;
            }
            let hit = this.hits[idx];
            let end = (hit.t + hit.len) / this.ticksPerSecond();
            if (seconds >= end) {
                this.holdIdx[lane] = -1;
                this.completeHold(hit);
            }
        }
    }

    runAutopilot(): void {
        if (this.autopilot == 0) {
            return;
        }
        let mode = this.autopilot;
        // Mode 4 plays through the real press path and spends the first
        // ready First Light itself (proving manual activation); other modes
        // hold a ready meter so the finale fallback can be validated.
        if (mode == 4 && this.firstLightSeq == 0 && this.sprintLeft <= 0
            && this.sprintCharge >= 1.0) {
            this.activateFirstLight(false);
        }
        if (mode == 4) {
            // Real press path, including holds and chords: a regression
            // hook for the hold head/tail and chord-pair code without a
            // device. A due chord is pressed lane-by-lane in this same
            // call (spread 0 ms), so press() completes it through the
            // pair path rather than the single-lane path.
            let now = this.clockSeconds();
            for (let i = 0; i < this.hits.length; i++) {
                let hit = this.hits[i];
                if (hit.judged || hit.pressAt >= 0) {
                    continue;
                }
                if (hit.lane >= 0 && hit.lane < 4 && this.holdIdx[hit.lane] >= 0) {
                    continue;
                }
                if (hit.t / this.ticksPerSecond() <= now) {
                    if (hit.chordSize > 1) {
                        for (let j = 0; j < this.hits.length; j++) {
                            let mate = this.hits[j];
                            if (mate.t != hit.t || mate.judged || mate.pressAt >= 0) {
                                continue;
                            }
                            if (mate.lane >= 0 && mate.lane < 4
                                && this.holdIdx[mate.lane] >= 0) {
                                continue;
                            }
                            this.press(mate.lane);
                        }
                    } else {
                        this.press(hit.lane);
                    }
                }
            }
            return;
        }
        let delay = mode == 2 ? 0.06 : mode == 3 ? 0.02 : 0;
        let seconds = this.clockSeconds();
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            if (hit.judged) {
                continue;
            }
            let due = hit.t / this.ticksPerSecond() + delay;
            if (due > seconds) {
                break;
            }
            // Modes 3 and 5 fail whole phrases in pairs (phrases 2-3, 6-7,
            // ...) and recover on the rest. Mode 3 also exercises the idle
            // pause path; mode 5 is the clean recovery demonstration.
            if ((mode == 3 || mode == 5) && (hit.phrase % 4) >= 2) {
                continue;
            }
            // Mode 6 drops exactly the first note of every phrase, so after
            // the whale wakes the Sustain forgiveness can be observed making
            // those phrases clean anyway.
            if (mode == 6 && this.firstHitOfPhrase(i)) {
                continue;
            }
            this.judge(hit, mode == 2 ? 1 : 0);
        }
    }

    firstHitOfPhrase(index: i32): bool {
        let phrase = this.hits[index].phrase;
        for (let j = 0; j < index; j++) {
            if (this.hits[j].phrase == phrase) {
                return false;
            }
        }
        return true;
    }

    judgeMisses(): void {
        let window = this.lateWindow();
        let seconds = this.clockSeconds();
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            if (hit.judged) {
                continue;
            }
            // Pending chord lanes belong to resolveStaleChords, which runs
            // first in advance(); never miss one out from under its chord.
            if (hit.chordSize > 1 && hit.pressAt >= 0) {
                continue;
            }
            if (hit.t / this.ticksPerSecond() + window < seconds) {
                this.judge(hit, 3);
            }
        }
    }

    fillBoard(): void {
        let buffer = board();
        // The carve signal: which way the next gate lies, normalized so the
        // rider can start drifting before the stroke lands. Center when
        // nothing is coming.
        if (this.pNextLane != null) {
            var laneTarget = 0.0;
            for (let i = 0; i < this.hits.length; i++) {
                let hit = this.hits[i];
                if (hit.judged) {
                    continue;
                }
                let laneCount = this.chart != null ? this.chart!.lanes : 4;
                laneTarget = laneCount >= 4
                    ? (<f64>hit.lane - 1.5) / 1.5
                    : (<f64>hit.lane - 0.5) * 2.0;
                break;
            }
            this.pNextLane!.value = laneTarget;
        }
        buffer.clear();
        buffer.lanes = this.screen == 2 ? 2
            : (this.chart != null ? this.chart!.lanes : 4);
        let now = this.ticksF();
        let look = this.lookAheadSeconds() * this.ticksPerSecond();
        buffer.lookTicks = look;
        buffer.linkCount = 0;
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            let until = hit.t - now;
            if (hit.judged) {
                // A held note stays on the board while it is held: state 1,
                // ribbon length shrinking to the release point.
                if (hit.grade >= 0 && hit.grade <= 2 && hit.len >= 12
                    && hit.t + hit.len > now && this.holdIdx[hit.lane] == i) {
                    buffer.push(hit.lane, 0, hit.t + hit.len - now, 1);
                }
                continue;
            }
            if (until > look) {
                break;
            }
            if (until < -0.25 * this.ticksPerSecond()) {
                continue;
            }
            buffer.push(hit.lane, until, hit.len, 0);
            if (buffer.count >= 64) {
                break;
            }
        }
        // Chord connectors: same-tick pairs join with a thin bar.
        for (let i = 0; i < buffer.count && buffer.linkCount < 8; i++) {
            if (buffer.state[i] != 0) {
                continue;
            }
            for (let j = i + 1; j < buffer.count && buffer.linkCount < 8; j++) {
                if (buffer.state[j] != 0 || buffer.lane[j] == buffer.lane[i]) {
                    continue;
                }
                if (Math.abs(buffer.ticksUntil[i] - buffer.ticksUntil[j]) < 0.5) {
                    buffer.linkA[buffer.linkCount] = buffer.lane[i];
                    buffer.linkB[buffer.linkCount] = buffer.lane[j];
                    buffer.linkUntil[buffer.linkCount] = buffer.ticksUntil[i];
                    buffer.linkCount++;
                }
            }
        }
    }

    finish(): void {
        // Finale fallback: a full, unspent First Light releases as the run
        // ends so even a passive ride gets its major cast and dawn gain.
        if (this.screen == 4 && this.sprintLeft <= 0 && this.sprintCharge >= 1.0) {
            this.activateFirstLight(true);
        }
        this.finished = true;
        this.finishedAt = this.runClock;
        this.finalWoken = this.computeWorldWoken();
        let acc = this.judged > 0 ? this.accuracy() : 1;
        let total = this.hits.length;
        let musicians = this.musicianCount();
        let awake = this.awakeCount();
        // A run with no hits earns nothing: medals and the unlock only count
        // when the player actually played more notes than they missed.
        let participated = this.judged > this.misses;
        this.medals = participated ? 1 : 0;
        if (participated && acc >= 0.9) {
            this.medals |= 2;
        }
        if (participated && musicians > 0 && awake >= musicians) {
            this.medals |= 4;
        }
        if (this.level >= 0 && this.level < 3 && this.routeId >= 1 && this.routeId <= 5) {
            let slot = (this.routeId - 1) * 3 + this.level;
            if (this.medals > this.bestMedals[slot]) {
                this.bestMedals[slot] = this.medals;
            }
            // Ghost: keep the best run's score curve for this route x level.
            if (this.score > <f64>this.bestScore[slot]) {
                this.bestScore[slot] = <i32>Math.round(this.score);
                while (this.runSamples.length < 32) {
                    this.runSamples.push(<i32>Math.round(this.score));
                }
                while (this.ghostCurve.length < 15 * 32) {
                    this.ghostCurve.push(0);
                }
                for (let k = 0; k < 32; k++) {
                    this.ghostCurve[slot * 32 + k] = this.runSamples[k];
                }
            }
        }
        this.setScreen(6);
        let hitsCount = this.judged - this.misses;
        this.resultLine = (<i64>hitsCount).toString() + " of " + (<i64>total).toString()
            + " notes on the pulse";
        if (this.ctx != null) {
            this.ctx!.log("core: finished " + this.resultLine
                + ", holds " + (<i64>this.holdsDone).toString()
                + ", chords " + (<i64>this.chordsComplete).toString()
                + "/" + (<i64>this.chordsTotal).toString()
                + ", band answers " + (<i64>this.answersFired).toString());
        }
    }

    accuracy(): f64 {
        return this.judged > 0
            ? (this.perfect + 0.7 * this.great + 0.4 * this.good) / this.judged
            : 1;
    }

    // Scale of a results medallion after its strike time: sampled spring
    // 0.78 -> 1.08 -> 0.97 -> 1.00 over ~0.4 s, then a soft cubic settle.
    // Used by the ArtMedals vector icons.
    medalSettle(age: f64): f64 {
        if (age <= 0) {
            return 0.78;
        }
        if (age < 0.12) {
            let k = age / 0.12;
            let e = 1 - (1 - k) * (1 - k);
            return 0.78 + 0.30 * e;
        }
        if (age < 0.24) {
            let k = (age - 0.12) / 0.12;
            let e = k * k * (3 - 2 * k);
            return 1.08 - 0.11 * e;
        }
        let k = Math.min(1, (age - 0.24) / 0.16);
        let e = 1 - (1 - k) * (1 - k) * (1 - k);
        return 0.97 + 0.03 * e;
    }

    // Tiny rotational correction for the same medallion pop; settles to 0.
    medalTilt(age: f64): f64 {
        if (age <= 0) {
            return 0;
        }
        return 0.06 * Math.exp(-age * 16.0) * Math.sin(age * 34.0);
    }

    publish(): void {
        let ticks = this.ticksF();
        let shownTicks = ticks > 0 ? ticks : 0;
        if (this.pSongTicks != null) {
            this.pSongTicks!.value = shownTicks;
        }
        if (this.pSongSeconds != null) {
            this.pSongSeconds!.value = this.clockSeconds();
        }
        if (this.pCountIn != null) {
            this.pCountIn!.value = this.countInSeconds;
        }
        if (this.pBeatPhase != null) {
            let phase = shownTicks / 12;
            phase = phase - Math.floor(phase);
            this.pBeatPhase!.value = phase;
        }
        let bars = 0;
        if (this.song != null && ticks >= 0) {
            bars = <i32>Math.floor(ticks / (12 * this.song!.beatsPerBar)) + 1;
        }
        if (this.pBar != null) {
            this.pBar!.value = bars;
        }
        if (this.pBeatsPerBar != null) {
            this.pBeatsPerBar!.value = this.song != null ? this.song!.beatsPerBar : 4;
        }
        if (this.pSection != null) {
            let section = 0;
            if (this.song != null && bars > 0) {
                section = this.song!.sectionIndexAt(bars - 1);
            }
            this.pSection!.value = section;
        }
        if (this.pClockState != null) {
            this.pClockState!.value = this.clockState;
        }
        if (this.pScore != null) {
            this.pScore!.value = this.score;
        }
        if (this.pStreak != null) {
            this.pStreak!.value = this.streak;
        }
        if (this.pMultiplier != null) {
            this.pMultiplier!.value = this.multiplier();
        }
        if (this.pSpeed != null) {
            this.pSpeed!.value = this.momentum;
        }
        if (this.pGroove != null) {
            this.pGroove!.value = this.groove;
        }
        if (this.pTiming != null) {
            this.pTiming!.value = this.runClock < this.timingUntil ? this.timingText : "";
        }
        if (this.pSprintCharge != null) {
            this.pSprintCharge!.value = this.sprintCharge;
        }
        if (this.pSprinting != null) {
            this.pSprinting!.value = this.sprintLeft > 0;
        }
        if (this.pAccuracy != null) {
            this.pAccuracy!.value = this.accuracy();
        }
        if (this.pHitSeq != null) {
            this.pHitSeq!.value = this.hitSeq;
        }
        if (this.pHitLane != null) {
            this.pHitLane!.value = this.lastLane;
        }
        if (this.pHitGrade != null) {
            this.pHitGrade!.value = this.lastGrade;
        }
        if (this.pStarted != null) {
            this.pStarted!.value = this.audioStarted && !this.finished;
        }
        if (this.pPracticeStep != null) {
            this.pPracticeStep!.value = board().practice;
        }
        if (this.pFinished != null) {
            this.pFinished!.value = this.finished;
        }
        if (this.pResult != null) {
            this.pResult!.value = this.resultLine;
        }
        if (this.pPhraseSeq != null) {
            this.pPhraseSeq!.value = this.phraseSeq;
        }
        if (this.pPhraseClean != null) {
            this.pPhraseClean!.value = this.phraseClean;
        }
        // First Light / Dawnwave contract published to the UI and 3D world.
        // Waves and First Light flags are zeroed off the ride so the title,
        // routes, results and cover never inherit a stale cast.
        let ridingLive = this.screen == 4;
        let visibleRun = this.screen == 4 || this.screen == 5 || this.screen == 6;
        let wokenPct = 0.0;
        if (visibleRun) {
            wokenPct = this.finished ? this.finalWoken : this.computeWorldWoken();
        }
        this.worldWokenValue = wokenPct;
        let grade = 0;
        if (wokenPct >= 90) {
            grade = 3;
        } else if (wokenPct >= 75) {
            grade = 2;
        } else if (wokenPct >= 55) {
            grade = 1;
        }
        if (this.pCleanPhrases != null) {
            this.pCleanPhrases!.value = this.cleanPhrases;
        }
        if (this.pWaveSeq != null) {
            this.pWaveSeq!.value = ridingLive ? this.waveSeq : 0;
        }
        if (this.pWavePower != null) {
            this.pWavePower!.value = ridingLive ? this.wavePower : 0;
        }
        if (this.pPhrasePower != null) {
            this.pPhrasePower!.value = ridingLive ? this.phrasePower : 0;
        }
        if (this.pFirstLightReady != null) {
            this.pFirstLightReady!.value = ridingLive && this.sprintLeft <= 0
                && this.sprintCharge >= 1.0 ? 1 : 0;
        }
        if (this.pFirstLightActive != null) {
            this.pFirstLightActive!.value = ridingLive && this.sprintLeft > 0 ? 1 : 0;
        }
        if (this.pFirstLightSeq != null) {
            this.pFirstLightSeq!.value = this.firstLightSeq;
        }
        if (this.pFirstLightLeft != null) {
            this.pFirstLightLeft!.value = ridingLive ? Math.max(0, this.sprintLeft) : 0;
        }
        if (this.pFirstLightRelease != null) {
            this.pFirstLightRelease!.value = ridingLive
                ? Math.max(0, this.firstLightReleaseLeft) : 0;
        }
        if (this.pWorldWoken != null) {
            this.pWorldWoken!.value = wokenPct;
        }
        if (this.pMusiciansAwake != null) {
            this.pMusiciansAwake!.value = this.awakeCount();
        }
        if (this.pDawnGrade != null) {
            this.pDawnGrade!.value = grade;
        }
        if (this.pDuskRelapse != null) {
            this.pDuskRelapse!.value = Math.min(1, this.duskRelapse * 2);
        }
        if (this.pWaveAt != null) {
            this.pWaveAt!.value = ridingLive ? this.waveAt : 0;
        }
        if (this.pFirstLightAt != null) {
            this.pFirstLightAt!.value = this.firstLightSeq > 0 ? this.firstLightAt : 0;
        }
        if (this.pPhraseAt != null) {
            this.pPhraseAt!.value = this.phraseAt;
        }
        if (this.pWakeSeq != null) {
            this.pWakeSeq!.value = this.wakeSeq;
        }
        if (this.pWakeAt != null) {
            this.pWakeAt!.value = this.wakeAt;
        }
        if (this.pWakeWho != null) {
            this.pWakeWho!.value = this.wakeWho;
        }
        if (this.pMedals != null) {
            this.pMedals!.value = this.medals;
        }
        for (let i = 0; i < MAX_MUSICIANS; i++) {
            if (this.pAwake[i] != null) {
                this.pAwake[i]!.value = this.awake[i] ? 1 : 0;
            }
        }
        if (this.pStalls != null) {
            this.pStalls!.value = this.latest.stalls;
        }
        // Artboard art: one screen at a time, faded in with the screen, laid
        // out with the same numbers the HUD uses (ui.as drawTitle/drawLevels/
        // drawResults), and dimmed for a locked route and an unearned medal.
        let artFade = this.fadeT < 1 ? this.fadeT : 1;
        let aw = this.width > 0 ? this.width : 390;
        let ah = this.height > 0 ? this.height : 844;
        let acx = aw * 0.5;
        if (this.pArtTitle != null) {
            this.pArtTitle!.value = this.screen == 0 ? artFade : 0;
        }
        if (this.pArtTitleX != null) {
            this.pArtTitleX!.value = acx;
        }
        let coverShot = this.pCover != null && this.pCover!.value > 0.5;
        if (this.pArtTitleY != null) {
            // Landscape pulls the wordmark up so it clears the title buttons.
            this.pArtTitleY!.value = coverShot ? ah * 0.115
                : (ah < 560 ? ah * 0.14 + 9.2 : ah * 0.125 + 9.2);
        }
        // The cover render is a square at 1024: the fixed-coordinate art has to
        // be scaled up to sit on it; narrow viewports scale it down to fit.
        let titleScale = coverShot ? aw / 550.0 : Math.min(ah < 560 ? 0.75 : 1, aw / 390.0);
        if (this.pArtTitleSX != null) {
            this.pArtTitleSX!.value = titleScale;
        }
        if (this.pArtTitleSY != null) {
            this.pArtTitleSY!.value = titleScale;
        }
        let cardW = Math.min(aw * 0.82, 480);
        // Compact spacing in landscape; mirrors drawLevels/buttonsFor.
        let compact = ah < 560;
        let cardsY = routeCardsY(ah);
        let routeH = compact ? 36 : Math.max(40, Math.min(62, ah * 0.075));
        let routeGap = compact ? 8 : Math.min(10, cardW * 0.03);
        let routeW = (cardW - routeGap * 2) / 3;
        if (this.pArtCards != null) {
            this.pArtCards!.value = this.screen == 1 ? artFade : 0;
        }
        if (this.pArtCardsX != null) {
            this.pArtCardsX!.value = acx;
        }
        if (this.pArtCardsY != null) {
            this.pArtCardsY!.value = cardsY + routeH * 0.5;
        }
        if (this.pArtCardsSX != null) {
            this.pArtCardsSX!.value = routeW / 100;
        }
        if (this.pArtCardsSY != null) {
            this.pArtCardsSY!.value = routeH / 62;
        }
        if (this.pArtCard1 != null) {
            this.pArtCard1!.value = this.routeId == 1 ? 1 : 0.78;
        }
        if (this.pArtCard2 != null) {
            this.pArtCard2!.value = this.routeId == 2 ? 1
                : (this.routeFinished(1) ? 0.78 : 0.3);
        }
        if (this.pArtCard3 != null) {
            this.pArtCard3!.value = this.routeId == 3 ? 1
                : (this.routeFinished(2) ? 0.78 : 0.3);
        }
        // Route 4-5 card art (second row) and the picked-card lift/settle.
        let w2 = (cardW - routeGap) * 0.5;
        let row2Y = cardsY + routeH + routeGap;
        let cards2SX = w2 / 100;
        if (this.pArtCards2 != null) {
            this.pArtCards2!.value = this.screen == 1 ? artFade : 0;
        }
        if (this.pArtCards2X != null) {
            this.pArtCards2X!.value = acx;
        }
        if (this.pArtCards2Y != null) {
            this.pArtCards2Y!.value = row2Y + routeH * 0.5;
        }
        if (this.pArtCards2SX != null) {
            this.pArtCards2SX!.value = cards2SX;
        }
        if (this.pArtCards2SY != null) {
            this.pArtCards2SY!.value = routeH / 62;
        }
        let card4Picked = this.routeId == 4;
        let card5Picked = this.routeId == 5;
        if (this.pArtCard4 != null) {
            this.pArtCard4!.value = card4Picked ? 1
                : (this.routeFinished(3) ? 0.78 : 0.3);
        }
        if (this.pArtCard5 != null) {
            this.pArtCard5!.value = card5Picked ? 1
                : (this.routeFinished(4) ? 0.78 : 0.3);
        }
        if (this.pArtCard4X != null) {
            this.pArtCard4X!.value = -((w2 + routeGap) * 0.5) / cards2SX;
        }
        if (this.pArtCard5X != null) {
            this.pArtCard5X!.value = ((w2 + routeGap) * 0.5) / cards2SX;
        }
        let pickedLift = this.screen == 1
            ? -3.6 * (1 - Math.exp(-this.pickedAge * 12.0) * Math.cos(this.pickedAge * 24.0))
            : 0;
        if (this.pArtCard1Y != null) {
            this.pArtCard1Y!.value = this.routeId == 1 ? pickedLift : 0;
        }
        if (this.pArtCard2Y != null) {
            this.pArtCard2Y!.value = this.routeId == 2 ? pickedLift : 0;
        }
        if (this.pArtCard3Y != null) {
            this.pArtCard3Y!.value = this.routeId == 3 ? pickedLift : 0;
        }
        if (this.pArtCard4Y != null) {
            this.pArtCard4Y!.value = card4Picked ? pickedLift : 0;
        }
        if (this.pArtCard5Y != null) {
            this.pArtCard5Y!.value = card5Picked ? pickedLift : 0;
        }
        let resultsT = this.finished ? this.runClock - this.finishedAt : 0;
        if (this.pArtMedals != null) {
            this.pArtMedals!.value = this.screen == 6 ? 1 : 0;
        }
        if (this.pArtMedalsX != null) {
            this.pArtMedalsX!.value = acx;
        }
        if (this.pArtMedalsY != null) {
            this.pArtMedalsY!.value = ah < 560 ? ah * 0.08 + 186 : ah * 0.22 + 230;
        }
        if (this.pArtMedal1 != null) {
            this.pArtMedal1!.value = resultsT > 0.15
                ? ((this.medals & 1) != 0 ? 1 : 0.22) : 0;
        }
        if (this.pArtMedal2 != null) {
            this.pArtMedal2!.value = resultsT > 0.45
                ? ((this.medals & 2) != 0 ? 1 : 0.22) : 0;
        }
        if (this.pArtMedal3 != null) {
            this.pArtMedal3!.value = resultsT > 0.75
                ? ((this.medals & 4) != 0 ? 1 : 0.22) : 0;
        }
        let m1s = this.medalSettle(resultsT - 0.15);
        let m2s = this.medalSettle(resultsT - 0.45);
        let m3s = this.medalSettle(resultsT - 0.75);
        if (this.pArtMedal1SX != null) {
            this.pArtMedal1SX!.value = m1s;
        }
        if (this.pArtMedal1SY != null) {
            this.pArtMedal1SY!.value = m1s;
        }
        if (this.pArtMedal2SX != null) {
            this.pArtMedal2SX!.value = m2s;
        }
        if (this.pArtMedal2SY != null) {
            this.pArtMedal2SY!.value = m2s;
        }
        if (this.pArtMedal3SX != null) {
            this.pArtMedal3SX!.value = m3s;
        }
        if (this.pArtMedal3SY != null) {
            this.pArtMedal3SY!.value = m3s;
        }
        let m1r = this.medalTilt(resultsT - 0.15);
        let m2r = this.medalTilt(resultsT - 0.45);
        let m3r = this.medalTilt(resultsT - 0.75);
        if (this.pArtMedal1Rot != null) {
            this.pArtMedal1Rot!.value = m1r;
        }
        if (this.pArtMedal2Rot != null) {
            this.pArtMedal2Rot!.value = m2r;
        }
        if (this.pArtMedal3Rot != null) {
            this.pArtMedal3Rot!.value = m3r;
        }
        // Dawn Sigil: the artboard vector rune replaces the script geometry;
        // layers bound to READY / ACTIVE / relapse springs and eight charge
        // petals driven by sprintCharge. Same top-right shelf as the touch
        // target in handlePointer.
        let sigilOpacity = this.screen == 4 ? artFade : (this.screen == 5 ? artFade * 0.4 : 0);
        if (this.pArtSigil != null) {
            this.pArtSigil!.value = sigilOpacity;
        }
        let sigilTop = ah * 0.072;
        let sigilCompact = ah < 560;
        if (this.pArtSigilX != null) {
            this.pArtSigilX!.value = sigilCompact ? aw - 140 : aw - 45;
        }
        if (this.pArtSigilY != null) {
            this.pArtSigilY!.value = sigilCompact ? sigilTop + 6 : 31;
        }
        let sigilCharge = Math.min(1, Math.max(0, this.sprintCharge));
        let sigilReadyAmt = Math.min(1, Math.max(0, this.sigilReadyAnim));
        let sigilActiveAmt = Math.min(1, Math.max(0, this.sigilActiveAnim));
        let sigilRelapseAmt = this.screen == 4 || this.screen == 5
            ? Math.min(1, Math.max(0, this.sigilRelapseAnim)) : 0;
        let sigilPulse = this.screen == 4 ? Math.sin(this.runClock * 8.0) : 0;
        let sigilScale = 0.72 * (1 + 0.045 * sigilCharge + 0.075 * sigilReadyAmt
            + 0.12 * sigilActiveAmt - 0.045 * sigilRelapseAmt
            + 0.018 * sigilReadyAmt * sigilPulse
            + 0.02 * sigilActiveAmt * Math.sin(this.runClock * 11.0));
        if (this.pArtSigilSX != null) {
            this.pArtSigilSX!.value = sigilScale;
        }
        if (this.pArtSigilSY != null) {
            this.pArtSigilSY!.value = sigilScale;
        }
        let sigilDamp = 1 - 0.75 * sigilRelapseAmt;
        let sigilCoreAmt = Math.min(1,
            Math.max(sigilCharge, Math.max(sigilReadyAmt, sigilActiveAmt))) * sigilDamp;
        if (this.pArtSigilCore != null) {
            this.pArtSigilCore!.value = sigilCoreAmt;
        }
        if (this.pArtSigilReady != null) {
            this.pArtSigilReady!.value = this.screen == 4 ? sigilReadyAmt * sigilDamp : 0;
        }
        if (this.pArtSigilActive != null) {
            this.pArtSigilActive!.value = this.screen == 4 ? sigilActiveAmt * sigilDamp : 0;
        }
        if (this.pArtSigilRelapse != null) {
            this.pArtSigilRelapse!.value = sigilRelapseAmt;
        }
        // Boiling ink edge: three nearly identical ring variants step on twos
        // at ~12 fps (hold-style, no blending); the centre and charge stay
        // stable/readable. Pattern avoids an obvious 1-2-3 cycle.
        let boilPattern = [0, 1, 2, 1, 2, 0, 2, 0, 1, 0, 2, 1];
        let boilStep = <i32>Math.floor(this.runClock * 12.0);
        let boil = this.screen == 4 || this.screen == 5
            ? boilPattern[boilStep % 12] : -1;
        if (this.pArtSigilBoil1 != null) {
            this.pArtSigilBoil1!.value = boil == 0 ? 1 : 0;
        }
        if (this.pArtSigilBoil2 != null) {
            this.pArtSigilBoil2!.value = boil == 1 ? 1 : 0;
        }
        if (this.pArtSigilBoil3 != null) {
            this.pArtSigilBoil3!.value = boil == 2 ? 1 : 0;
        }
        for (let i = 0; i < 8; i++) {
            if (this.pArtSigilRay[i] != null) {
                let ramp = Math.min(1, Math.max(0, sigilCharge * 8.0 - <f64>i));
                let lit = Math.max(ramp, Math.max(sigilReadyAmt, sigilActiveAmt)) * sigilDamp;
                if (this.screen != 4 && this.screen != 5) {
                    lit = 0;
                }
                this.pArtSigilRay[i]!.value = lit;
            }
        }
        if (this.pDailyOn != null) {
            this.pDailyOn!.value = this.dailyMode ? 1 : 0;
        }
        if (this.pEncoreLoop != null) {
            this.pEncoreLoop!.value = this.encoreLoop;
        }
        let ghostSlot = (this.routeId - 1) * 3 + this.level;
        let ghostBest = (ghostSlot >= 0 && ghostSlot < 15) ? this.bestScore[ghostSlot] : 0;
        let ghostDelta = 0;
        if (ghostBest > 0 && this.ghostCurve.length >= 15 * 32) {
            let gp = Math.max(0, Math.min(1, this.progressValue)) * 31;
            let gi = <i32>Math.floor(gp);
            let gf = gp - <f64>gi;
            let ga = this.ghostCurve[ghostSlot * 32 + gi];
            let gb = this.ghostCurve[ghostSlot * 32 + (gi < 31 ? gi + 1 : 31)];
            let expected = <f64>ga + (<f64>gb - <f64>ga) * gf;
            ghostDelta = <i32>(<f64>this.score - expected);
        }
        if (this.pGhostBest != null) {
            this.pGhostBest!.value = ghostBest;
        }
        if (this.pGhostDelta != null) {
            this.pGhostDelta!.value = ghostDelta;
        }
        if (this.pProgress != null) {
            this.pProgress!.value = this.progressValue;
        }
        if (this.pDawn != null) {
            this.pDawn!.value = this.dawnValue;
        }
        // Finale: 0 until the last eight bars of the song, then ramps to 1 by
        // the finish and holds. The sky stages the sunrise on it.
        let finale = this.song != null
            && (this.screen == 4 || this.screen == 5 || this.screen == 6)
            ? Math.max(0, Math.min(1, 1 - (1 - this.progressValue) * <f64>this.song!.bars / 8.0))
            : 0;
        if (this.finished) {
            finale = 1;
        }
        if (this.judged <= this.misses) {
            // A hitless run is a quiet road, not a sunrise.
            finale = 0;
        }
        if (this.pFinale != null) {
            this.pFinale!.value = finale;
        }
        // Whale wake: 0 until musician 1 joins, then one bar of song ticks
        // to 1 — the leap runs on the song clock and pauses with it.
        let whaleWake = this.awake[1] && this.whaleWakeTick >= 0
            ? Math.max(0, Math.min(1, (shownTicks - this.whaleWakeTick) / 48.0))
            : 0;
        if (this.pWhaleWake != null) {
            this.pWhaleWake!.value = whaleWake;
        }
        if (this.pScreen != null) {
            this.pScreen!.value = this.screenName(this.screen);
        }
        if (this.pScreenPrev != null) {
            this.pScreenPrev!.value = this.screenPrev >= 0
                ? this.screenName(this.screenPrev)
                : "none";
        }
        if (this.pFadeT != null) {
            this.pFadeT!.value = this.fadeT;
        }
        let routeBase = (this.routeId - 1) * 3;
        if (routeBase < 0 || routeBase > 12) {
            routeBase = 0;
        }
        if (this.pBestCruise != null) {
            this.pBestCruise!.value = this.bestMedals[routeBase];
        }
        if (this.pBestRhythm != null) {
            this.pBestRhythm!.value = this.bestMedals[routeBase + 1];
        }
        if (this.pBestVirtuoso != null) {
            this.pBestVirtuoso!.value = this.bestMedals[routeBase + 2];
        }
        if (this.pUnlocked2 != null) {
            this.pUnlocked2!.value = this.routeFinished(1) ? 1 : 0;
        }
        if (this.pUnlocked3 != null) {
            this.pUnlocked3!.value = this.routeFinished(2) ? 1 : 0;
        }
        if (this.pUnlocked4 != null) {
            this.pUnlocked4!.value = this.routeFinished(3) ? 1 : 0;
        }
        if (this.pUnlocked5 != null) {
            this.pUnlocked5!.value = this.routeFinished(4) ? 1 : 0;
        }
        if (this.pKeypadSeen != null) {
            this.pKeypadSeen!.value = this.seenKeypad || this.seenGamepad;
        }
        if (this.pHowtoLeft != null) {
            this.pHowtoLeft!.value = Math.max(0, HOWTO_PASS - this.howtoStreak);
        }
        if (this.pClicksLeft != null) {
            this.pClicksLeft!.value = this.latest.clicksLeft;
        }
        if (this.pResultsT != null) {
            this.pResultsT!.value = this.finished ? this.runClock - this.finishedAt : 0;
        }
        if (this.pChorusTotal != null) {
            this.pChorusTotal!.value = this.musicianCount();
        }
        if (this.pHintMode != null) {
            this.pHintMode!.value = this.seenGamepad ? 2
                : (this.seenPointer && !this.seenKeypad) ? 0 : 1;
        }
        if (this.pCalibPhase != null) {
            // Position inside the beat for the calibration dot, shifted by the
            // player's offset so the dot lands with the click they hear.
            let beat = this.beatSeconds();
            let phase = 0.0;
            if (this.clickEngine && this.latest.clickPhase > 0) {
                phase = this.latest.clickPhase;
            } else if (this.audioStarted) {
                let t = this.runClock;
                phase = beat > 0 ? t / beat : 0;
                phase = phase - Math.floor(phase);
            }
            phase = phase - this.audioOffsetMs / 1000 / beat;
            phase = phase - Math.floor(phase);
            this.pCalibPhase!.value = phase;
        }
    }

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
    }

    override advance(seconds: f64): bool {
        this.syncSettings();
        // Dev C art motion: spring the sigil READY/ACTIVE layers and track the
        // route pick settle. Pause holds these springs with the chart.
        if (this.screen != 5) {
            let dt = Math.min(0.05, seconds);
            let riding = this.screen == 4;
            let readyTarget = riding && this.sprintLeft <= 0 && this.sprintCharge >= 1.0 ? 1.0 : 0.0;
            let activeTarget = riding && this.sprintLeft > 0 ? 1.0 : 0.0;
            this.sigilReadyVel += ((readyTarget - this.sigilReadyAnim) * 190.0
                - this.sigilReadyVel * 15.0) * dt;
            this.sigilReadyAnim += this.sigilReadyVel * dt;
            this.sigilActiveVel += ((activeTarget - this.sigilActiveAnim) * 210.0
                - this.sigilActiveVel * 16.0) * dt;
            this.sigilActiveAnim += this.sigilActiveVel * dt;
            let relapseTarget = riding ? Math.min(1, this.duskRelapse * 4.0) : 0.0;
            this.sigilRelapseAnim += (relapseTarget - this.sigilRelapseAnim)
                * Math.min(1, dt * 9.0);
            if (this.screen == 1) {
                if (this.routeId != this.pickedRouteSeen) {
                    this.pickedRouteSeen = this.routeId;
                    this.pickedAge = 0;
                } else {
                    this.pickedAge += dt;
                }
            } else {
                this.pickedRouteSeen = -1;
                this.pickedAge = 99;
            }
        }
        if (this.fadeT < 1) {
            this.fadeT = Math.min(1, this.fadeT + seconds / FADE_SECONDS);
            if (this.fadeT >= 1) {
                this.screenPrev = -1;
            }
        }
        if (this.screen != 4 && this.level != this.loadedLevel
            && this.screen != 6) {
            // A level picked on the routes screen reloads the chart without
            // starting audio; ride entry goes through startRide instead.
            this.loadRun();
        } else if (this.screen == 4 && !this.audioStarted
            && (this.routeId != this.loadedRoute || this.level != this.loadedLevel)) {
            // Practice is still pre-audio, so a host/test harness may select
            // a route or level here without leaving the old chart underneath.
            // loadRun resets the board for a fresh run; keep the practice gate
            // itself open so its two teaching strokes still start the song.
            let practiceStep = board().practice;
            this.loadRun();
            if (practiceStep > 0) {
                board().practice = practiceStep;
            }
        }
        // Pad ages tick even before audio starts (practice uses them).
        board().age(seconds);
        if (!this.audioStarted) {
            this.clockState = 0;
            this.publish();
            return true;
        }
        if (this.screen == 5) {
            // Paused (manual or idle): hold the chart, grace, score and pad
            // ages frozen; publish so the processor snapshot stays fresh.
            this.publish();
            return true;
        }
        this.runClock += seconds;
        this.updateClock(seconds);
        if (this.gracePending) {
            if (this.latest.counting > 0) {
                this.resumeCountingSeen = true;
            } else if (this.screen == 4
                && (this.resumeCountingSeen || this.useFallback)) {
                this.graceUntil = this.runClock + RESUME_GRACE_SECONDS;
                this.gracePending = false;
                this.resumeCountingSeen = false;
            }
        }
        if (this.screen == 4 && this.latest.counting <= 0) {
            this.runAutopilot();
            this.resolveStaleChords();
            this.judgeMisses();
            // Idle auto-pause: four straight misses AND no press in the last
            // two seconds means the player walked away — park the ride rather
            // than let the chart fail in silence. Real presses reset both.
            // Autopilot rides keep running (mode 3 exercises the pause path).
            if (this.screen == 4 && !this.finished
                && (this.autopilot == 0 || this.autopilot == 3)
                && this.missStreak >= 4 && this.runClock - this.lastStrokeAt >= 2.0) {
                board().idlePause = true;
                this.pauseRide();
                this.publish();
                return true;
            }
            this.completeDueHolds();
            this.fireDueFlourish();
            this.fireDueAnswers();
            this.fillBoard();
            if (!this.finished && this.song != null
                && this.clockSeconds() >= this.song!.seconds() + 0.5) {
                this.finish();
            }
        } else if (this.screen == 2) {
            this.judgeMisses();
            this.fillBoard();
            if (this.howtoStreak >= HOWTO_PASS || this.howtoJudged >= HOWTO_HITS) {
                this.finishHowto();
            }
        }
        // Sky drivers hold their last values once the run finishes: progress
        // is the fraction of the song played, dawn is the chorus share eased
        // toward its target so the sunrise does not snap.
        if (!this.finished && this.song != null && this.screen >= 4) {
            this.progressValue = Math.max(0, Math.min(1, this.clockSeconds() / this.song!.seconds()));
            if (!this.finished && this.lastSampleStep < 32) {
                let step = <i32>(Math.floor(this.progressValue * 32));
                if (step > this.lastSampleStep) {
                    for (let k = this.lastSampleStep + 1; k <= step && k < 32; k++) {
                        this.runSamples.push(<i32>Math.round(this.score));
                    }
                    this.lastSampleStep = step;
                }
            }
        }
        // The groove seeps back toward a dark idle between strokes; riding in
        // the pocket outruns the seep, and the dawn reads what is left.
        this.groove += (0.18 - this.groove) * Math.min(1, seconds * 0.25);
        // Dawn is mostly earned, not given: the song's progress and the woken
        // musicians light a little; riding in the pocket is what breaks it
        // open. A sloppy ride finishes still half in the dark.
        let dawnTarget = 0.0;
        if (this.audioStarted) {
            let musicians = this.musicianCount();
            let awakeShare = musicians > 0
                ? <f64>this.awakeCount() / <f64>musicians : 0;
            dawnTarget = 0.06 + 0.20 * this.progressValue + 0.16 * awakeShare
                + 0.58 * this.groove;
        }
        let flowTarget = this.flowStreak >= 24 ? 1.0 : 0.0;
        this.flowValue += (flowTarget - this.flowValue) * Math.min(1, seconds * (flowTarget > 0.5 ? 0.8 : 4.0));
        dawnTarget += this.flowValue * 0.10;
        // First Light and Bells Resonance push the sunrise; a recent broken
        // phrase or miss dims it briefly, then the warmth recovers.
        if (this.sprintLeft > 0) {
            dawnTarget += 0.14;
        }
        if (this.resonanceActive()) {
            dawnTarget += 0.03;
        }
        dawnTarget -= this.duskRelapse * 0.35;
        if (dawnTarget < 0) {
            dawnTarget = 0;
        }
        if (dawnTarget > 1.0) {
            dawnTarget = 1.0;
        }
        this.dawnValue += (dawnTarget - this.dawnValue) * Math.min(1, seconds * 1.5);
        this.duskRelapse += (0 - this.duskRelapse) * Math.min(1, seconds * 1.4);
        this.maybeAutoFirstLight();
        // First Light release tail: decays independently of the score bonus.
        if (this.firstLightReleaseLeft > 0 && this.sprintLeft <= 0) {
            this.firstLightReleaseLeft = Math.max(0, this.firstLightReleaseLeft - seconds);
        }
        // Momentum coasts back toward its floor: the ride slows but never
        // stops. A sprint pins it high while the seconds run out.
        if (this.sprintLeft > 0) {
            let sprintBefore = this.sprintLeft;
            this.sprintLeft = Math.max(0, this.sprintLeft - seconds);
            this.momentum = Math.min(1.35, this.momentum + seconds * 2.0);
            if (sprintBefore > 0 && this.sprintLeft <= 0) {
                this.beginFirstLightRelease();
            }
        } else if (this.momentum > 0.3) {
            this.momentum += (0.3 - this.momentum) * Math.min(1, seconds / 5.0);
        } else {
            this.momentum += (0.3 - this.momentum) * Math.min(1, seconds * 2.0);
        }
        // Live sky gain: the pad follows the groove frame to frame. On the
        // results screen keep publishing too — the streams may still be
        // queueing their last blocks, and a stale mask would leave a partial
        // reader blocking the engine's gate until the end.
        if (this.screen == 4
            || (this.screen == 6 && this.streams.length > 0
                && this.latest.ended == 0)) {
            this.publishKnobs();
        }
        this.publish();
        return true;
    }

    laneForKey(key: i32): i32 {
        if (this.level >= 2 && this.screen != 2) {
            if (key == KEY_D) {
                return 0;
            }
            if (key == KEY_F) {
                return 1;
            }
            if (key == KEY_J) {
                return 2;
            }
            if (key == KEY_K) {
                return 3;
            }
            return -1;
        }
        if (key == KEY_A || key == KEY_LEFT || key == KEY_D || key == KEY_F) {
            return 0;
        }
        if (key == KEY_RIGHT || key == KEY_J || key == KEY_K) {
            return 1;
        }
        return -1;
    }

    laneForPad(name: string): i32 {
        if (this.level >= 2 && this.screen != 2) {
            if (name == "leftShoulder") {
                return 0;
            }
            if (name == "leftTrigger") {
                return 1;
            }
            if (name == "rightTrigger") {
                return 2;
            }
            if (name == "rightShoulder") {
                return 3;
            }
            return -1;
        }
        if (name == "leftShoulder" || name == "leftTrigger" || name == "dpadLeft") {
            return 0;
        }
        if (name == "rightShoulder" || name == "rightTrigger" || name == "dpadRight") {
            return 1;
        }
        return -1;
    }

    override keyboardEvent(event: KeyboardEvent): bool {
        if (event.phase == "up") {
            this.seenKeypad = true;
            let upLane = this.laneForKey(<i32>event.key);
            if (upLane >= 0) {
                this.releaseLane(upLane);
                return true;
            }
            return false;
        }
        if (event.phase != "down") {
            return false;
        }
        this.seenKeypad = true;
        let key = <i32>event.key;
        if (this.screen == 0) {
            // The title has two focusable buttons. Enter/Space rides at once
            // when nothing is focused yet; arrows move between the two;
            // every other key keeps the old open-the-routes behaviour.
            if (key == KEY_ENTER || key == KEY_SPACE) {
                let list = this.freshButtons();
                if (list.focus >= 0 && list.focus < list.count && list.enabled[list.focus]) {
                    this.activateFocused();
                } else {
                    this.wakeSky();
                }
                return true;
            }
            if (key == KEY_LEFT || key == KEY_RIGHT
                || key == KEY_UP || key == KEY_DOWN) {
                let dx = key == KEY_LEFT ? -1 : key == KEY_RIGHT ? 1 : 0;
                let dy = key == KEY_UP ? -1 : key == KEY_DOWN ? 1 : 0;
                this.freshButtons().moveFocus(dx, dy);
                return true;
            }
            this.setScreen(1);
            return true;
        }
        if (this.screen == 4) {
            if (key == KEY_ESC || key == KEY_P) {
                // Practice is pre-ride: pause exits to routes.
                this.pauseRide();
                return true;
            }
            if (this.latest.counting > 0) {
                return true;
            }
            // Space is First Light's cast key; it never overlaps a lane key.
            if (key == KEY_SPACE) {
                this.activateFirstLight(false);
                return true;
            }
            let lane = this.laneForKey(key);
            if (lane >= 0) {
                this.press(lane);
                return true;
            }
            return false;
        }
        if (this.screen == 2) {
            if (key == KEY_ESC || key == KEY_ENTER || key == KEY_SPACE) {
                this.finishHowto();
                return true;
            }
            let lane = this.laneForKey(key);
            if (lane >= 0) {
                this.press(lane);
                return true;
            }
            return false;
        }
        if (this.screen == 3) {
            // Calibration: arrows nudge the offset directly; up/down and Tab
            // order still move focus through the buttons.
            if (key == KEY_LEFT) {
                this.bumpOffset(-1);
                return true;
            }
            if (key == KEY_RIGHT) {
                this.bumpOffset(1);
                return true;
            }
        }
        if (key == KEY_LEFT) {
            this.freshButtons().moveFocus(-1, 0);
            return true;
        }
        if (key == KEY_RIGHT) {
            this.freshButtons().moveFocus(1, 0);
            return true;
        }
        if (key == KEY_UP) {
            this.freshButtons().moveFocus(0, -1);
            return true;
        }
        if (key == KEY_DOWN) {
            this.freshButtons().moveFocus(0, 1);
            return true;
        }
        if (key == KEY_ENTER || key == KEY_SPACE) {
            this.activateFocused();
            return true;
        }
        if (key == KEY_ESC) {
            this.goBack();
            return true;
        }
        return false;
    }

    override pointerDown(event: PointerEvent): void {
        this.seenPointer = true;
        // Buttons win everywhere — the title's two live inside the old
        // tap-anywhere region, so they are tested before the fallback.
        let idx = this.freshButtons().hitAt(event.position.x, event.position.y);
        if (idx >= 0) {
            buttons().focus = idx;
            this.activate(buttons().id[idx]);
            event.hit();
            return;
        }
        if (this.screen == 0) {
            this.setScreen(1);
            event.hit();
            return;
        }
        if (this.screen == 4 && this.latest.counting > 0) {
            event.hit();
            return;
        }
        // Touch First Light: the top-right HUD shelf where the meter/sigil
        // lives. Only consumed when a cast is actually ready, so taps there
        // stay ordinary lane presses at every other moment.
        if (this.screen == 4 && this.sprintLeft <= 0 && this.sprintCharge >= 1.0) {
            let w = this.width > 0 ? this.width : 390;
            let h = this.height > 0 ? this.height : 844;
            // Mirror drawFirstLightSigil: in compact/landscape it moves left of
            // the accuracy/multiplier stack instead of staying at the corner.
            // The shelf is deliberately small: outside it, every touch remains
            // ordinary lane input even while First Light is ready.
            let top = h * 0.072;
            let sigilX = h < 560 ? w - 140 : w - 45;
            let sigilY = h < 560 ? top + 6 : 31;
            if (Math.abs(event.position.x - sigilX) <= 30
                && Math.abs(event.position.y - sigilY) <= 30) {
                this.activateFirstLight(false);
                event.hit();
                return;
            }
        }
        if (this.screen == 4 || this.screen == 2) {
            let lanes = this.screen == 2 || this.level < 2 ? 2 : 4;
            let width = this.width > 0 ? this.width : 390;
            let lane = <i32>Math.floor((event.position.x / width) * lanes);
            if (lane < 0) {
                lane = 0;
            }
            if (lane >= lanes) {
                lane = lanes - 1;
            }
            this.rememberPointerLane(event.id, lane);
            this.press(lane);
            event.hit();
        }
    }

    override pointerUp(event: PointerEvent): void {
        let trackedLane = this.takePointerLane(event.id);
        if (trackedLane >= 0) {
            // A lift belongs to the finger that started the stroke. It still
            // settles that lane even if the finger drifted across the lane
            // boundary, and it is consumed even if pause opened underneath it.
            if (this.screen == 4 && this.latest.counting <= 0) {
                this.releaseLane(trackedLane);
            }
            event.hit();
            return;
        }
        if (this.screen != 4 || this.latest.counting > 0) {
            return;
        }
        let lanes = this.level < 2 ? 2 : 4;
        let width = this.width > 0 ? this.width : 390;
        let lane = <i32>Math.floor((event.position.x / width) * lanes);
        if (lane < 0) {
            lane = 0;
        }
        if (lane >= lanes) {
            lane = lanes - 1;
        }
        if (this.holdIdx[lane] >= 0) {
            this.releaseLane(lane);
            event.hit();
        }
    }

    override gamepadEvent(event: GamepadEvent): bool {
        if (event.kind != "event" || event.changeKind != "button") {
            return false;
        }
        let name = event.intentButton;
        if (event.changeValue <= 0.5) {
            this.seenGamepad = true;
            if (name != null) {
                let upLane = this.laneForPad(name!);
                if (upLane >= 0) {
                    this.releaseLane(upLane);
                    return true;
                }
            }
            return false;
        }
        this.seenGamepad = true;
        if (name == null) {
            return true;
        }
        if (this.screen == 0) {
            // Mirror the keyboard: d-pad moves focus over the title buttons,
            // south/start rides First Light (or the focused button), anything
            // else keeps the old open-the-routes behaviour.
            if (name == "dpadLeft") {
                this.freshButtons().moveFocus(-1, 0);
            } else if (name == "dpadRight") {
                this.freshButtons().moveFocus(1, 0);
            } else if (name == "dpadUp") {
                this.freshButtons().moveFocus(0, -1);
            } else if (name == "dpadDown") {
                this.freshButtons().moveFocus(0, 1);
            } else if (name == "south" || name == "start") {
                let list = this.freshButtons();
                if (list.focus >= 0 && list.focus < list.count && list.enabled[list.focus]) {
                    this.activateFocused();
                } else {
                    this.wakeSky();
                }
            } else {
                this.setScreen(1);
            }
            return true;
        }
        if (this.screen == 4) {
            if (name == "start") {
                this.pauseRide();
                return true;
            }
            if (name == "south") {
                this.activateFirstLight(false);
                return true;
            }
            let lane = this.laneForPad(name!);
            if (lane >= 0) {
                this.press(lane);
                return true;
            }
            return true;
        }
        if (this.screen == 2) {
            let lane = this.laneForPad(name!);
            if (lane >= 0) {
                this.press(lane);
                return true;
            }
            if (name == "south" || name == "east") {
                this.finishHowto();
            }
            return true;
        }
        if (name == "dpadLeft") {
            this.freshButtons().moveFocus(-1, 0);
        } else if (name == "dpadRight") {
            this.freshButtons().moveFocus(1, 0);
        } else if (name == "dpadUp") {
            this.freshButtons().moveFocus(0, -1);
        } else if (name == "dpadDown") {
            this.freshButtons().moveFocus(0, 1);
        } else if (name == "south") {
            this.activateFocused();
        } else if (name == "east" || name == "start") {
            this.goBack();
        }
        return true;
    }
}
