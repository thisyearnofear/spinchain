// Game core: the song clock, input, judging and the board feed (contracts
// 3.1, 3.3 and 3.5). Music's Engine publishes the clock; this script starts it
// on the first input because web audio needs a gesture.

import { Layout, Context } from "rive/host";
import { KeyboardEvent, PointerEvent } from "rive/events";
import { Audio, AudioHandle, AudioSource, AudioSound } from "rive/audio";
import { Snapshot } from "rive/shared";
import { PropertyBoolean, PropertyNumber, PropertyString } from "rive/data";

import { SongPack, Song, Chart } from "./songpack";
import { Engine, EngineState } from "../music/engine";
import { board } from "./notes";

const KEY_SPACE = 32;
const KEY_A = 65;
const KEY_D = 68;
const KEY_F = 70;
const KEY_J = 74;
const KEY_K = 75;
const KEY_LEFT = 263;
const KEY_RIGHT = 262;

class Hit {
    t: i32 = 0;
    len: i32 = 0;
    lane: i32 = 0;
    judged: bool = false;
    grade: i32 = -1; // 0 perfect, 1 great, 2 good, 3 miss
}

export class GameCore extends Layout {
    pack: SongPack = new SongPack();
    song: Song? = null;
    chart: Chart? = null;
    hits: Array<Hit> = [];

    snapshot: Snapshot<EngineState> = Snapshot.create<EngineState>();
    latest: EngineState = new EngineState();
    player: AudioHandle? = null;
    mix: AudioSource? = null;
    sound: AudioSound? = null;

    audioStarted: bool = false;
    useFallback: bool = false;
    hadAudioClock: bool = false;
    audioWait: f64 = 0;
    runClock: f64 = 0;
    rawSeconds: f64 = -4;
    countInSeconds: f64 = 4;

    level: i32 = 1;
    routeId: i32 = 1;
    loadedLevel: i32 = -1;
    loadedRoute: i32 = -1;
    audioOffsetMs: f64 = 0;
    windowSetting: i32 = 0;
    noteSpeed: f64 = 1;
    autopilot: i32 = 0;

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
    pProgress: PropertyNumber? = null;
    pDawn: PropertyNumber? = null;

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
            this.pProgress = vm.getNumber("progress");
            this.pDawn = vm.getNumber("dawn");
        }

        if (!this.pack.load(context)) {
            context.log("core: the songs blob failed to load");
        } else {
            context.log("core: song pack loaded, " + (<i64>this.pack.songs.length).toString() + " song(s)");
        }
        this.syncSettings();
        this.song = this.songForRoute(this.routeId);
        this.loadRun();
        this.mix = context.audio("mix");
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
        }
        this.loadedLevel = this.level;
        this.loadedRoute = this.routeId;
        this.chart = this.song != null ? this.song!.chartForLevel(this.level) : null;
        this.hits = [];
        if (this.chart != null) {
            let notes = this.chart!.notes;
            for (let i = 0; i < notes.length; i++) {
                let note = notes[i];
                for (let lane = 0; lane < this.chart!.lanes; lane++) {
                    if ((note.laneMask & (1 << lane)) != 0) {
                        let hit = new Hit();
                        hit.t = note.t;
                        hit.len = note.len;
                        hit.lane = lane;
                        this.hits.push(hit);
                    }
                }
            }
        }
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

    lookAheadSeconds(): f64 {
        let base = this.level == 0 ? 2.4 : this.level == 1 ? 2.1 : 1.9;
        return base / this.noteSpeed;
    }

    multiplier(): f64 {
        let tens = <i32>(this.streak / 10);
        let value = 1 + tens;
        return value > 4 ? 4 : value;
    }

    beginAudio(): void {
        if (this.audioStarted) {
            return;
        }
        this.audioStarted = true;
        this.rawSeconds = -this.countInSeconds;
        this.runClock = 0;
        this.clockState = 1;
        this.snapshot.publish(this.latest);
        this.player = Audio.start(() => new Engine(), this.snapshot);
        // The mix carries the count-in, so it starts with the engine.
        if (this.mix != null) {
            this.sound = Audio.play(this.mix!);
            if (this.ctx != null) {
                this.ctx!.log(this.sound != null ? "core: mix playing" : "core: mix did not play (silent build)");
            }
        }
    }

    updateClock(seconds: f64): void {
        if (!this.useFallback) {
            this.snapshot.latestInto(this.latest);
            if (this.player != null && this.player!.failed != null) {
                this.useFallback = true;
            } else if (this.latest.state == 2) {
                this.useFallback = true;
            } else if (this.latest.sampleRate > 0) {
                let zero = this.latest.framesAtBeatZero;
                if (zero < 0) {
                    zero = this.countInSeconds * this.latest.sampleRate;
                }
                this.rawSeconds = (this.latest.framesRendered - zero) / this.latest.sampleRate;
                this.clockState = 1;
                this.audioWait = 0;
                this.hadAudioClock = true;
                return;
            } else {
                this.audioWait += seconds;
                if (this.audioWait < 0.5) {
                    return;
                }
                this.useFallback = true;
            }
        }
        this.clockState = 2;
        // Without a processor, the mix (if any) started at the tap, so the
        // count-in runs on time since the tap rather than freezing.
        if (this.hadAudioClock) {
            this.rawSeconds += seconds;
        } else {
            this.rawSeconds = this.runClock - this.countInSeconds;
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
        let points = grade == 0 ? 100 : grade == 1 ? 70 : grade == 2 ? 40 : 0;
        this.score += points * this.multiplier();
        this.hitSeq++;
        this.lastLane = hit.lane;
        this.lastGrade = grade;
    }

    press(lane: i32): void {
        let seconds = this.clockSeconds();
        let window = 0.135 * this.windowMultiplier();
        let best: Hit? = null;
        let bestDelta = 1000.0;
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            if (hit.judged || hit.lane != lane) {
                continue;
            }
            let delta = Math.abs(hit.t / this.ticksPerSecond() - seconds);
            if (delta <= window && delta < bestDelta) {
                best = hit;
                bestDelta = delta;
            }
        }
        if (best == null) {
            return;
        }
        let mult = this.windowMultiplier();
        let grade = bestDelta <= 0.045 * mult ? 0 : bestDelta <= 0.09 * mult ? 1 : 2;
        this.judge(best!, grade);
    }

    runAutopilot(): void {
        if (this.autopilot == 0) {
            return;
        }
        let mode = this.autopilot;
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
            if (mode == 3 && (i % 4) == 0) {
                continue;
            }
            this.judge(hit, mode == 2 ? 1 : 0);
        }
    }

    judgeMisses(): void {
        let window = 0.135 * this.windowMultiplier();
        let seconds = this.clockSeconds();
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            if (hit.judged) {
                continue;
            }
            if (hit.t / this.ticksPerSecond() + window < seconds) {
                this.judge(hit, 3);
            }
        }
    }

    fillBoard(): void {
        let buffer = board();
        buffer.clear();
        buffer.lanes = this.chart != null ? this.chart!.lanes : 4;
        let now = this.ticksF();
        let look = this.lookAheadSeconds() * this.ticksPerSecond();
        buffer.lookTicks = look;
        for (let i = 0; i < this.hits.length; i++) {
            let hit = this.hits[i];
            if (hit.judged) {
                continue;
            }
            let until = hit.t - now;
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
    }

    finish(): void {
        this.finished = true;
        let acc = this.judged > 0 ? this.accuracy() : 1;
        let total = this.hits.length;
        this.resultLine = (<i64>this.judged).toString() + "/" + (<i64>total).toString()
            + " notes · " + (<i64>Math.round(acc * 100)).toString() + "% · "
            + (<i64>Math.round(this.score)).toString();
        if (this.ctx != null) {
            this.ctx!.log("core: finished " + this.resultLine);
        }
    }

    accuracy(): f64 {
        return this.judged > 0
            ? (this.perfect + 0.7 * this.great + 0.4 * this.good) / this.judged
            : 1;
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
        if (this.pFinished != null) {
            this.pFinished!.value = this.finished;
        }
        if (this.pResult != null) {
            this.pResult!.value = this.resultLine;
        }
        // Sky drivers: progress is the ride's fraction of the song during a
        // ride, 0 otherwise; dawn follows progress, scaled by how clean the
        // run is, so a perfect ride reaches full sunrise at the finish.
        let progress = 0.0;
        if (this.audioStarted && !this.finished && this.song != null) {
            progress = Math.max(0, Math.min(1, this.clockSeconds() / this.song!.seconds()));
        }
        if (this.pProgress != null) {
            this.pProgress!.value = progress;
        }
        if (this.pDawn != null) {
            this.pDawn!.value = Math.max(0, Math.min(1, progress * 1.15)) * (0.35 + 0.65 * this.accuracy());
        }
    }

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
    }

    override advance(seconds: f64): bool {
        this.syncSettings();
        if (this.level != this.loadedLevel || this.routeId != this.loadedRoute) {
            this.loadRun();
        }
        if (!this.audioStarted) {
            this.clockState = 0;
            this.publish();
            return true;
        }
        this.runClock += seconds;
        this.updateClock(seconds);
        this.runAutopilot();
        this.judgeMisses();
        this.fillBoard();
        if (!this.finished && this.song != null
            && this.clockSeconds() >= this.song!.seconds() + 0.5) {
            this.finish();
        }
        this.publish();
        return true;
    }

    laneForKey(key: i32): i32 {
        if (this.level >= 2) {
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

    override keyboardEvent(event: KeyboardEvent): bool {
        if (event.phase == "repeat") {
            return false;
        }
        if (event.phase != "down") {
            return false;
        }
        this.beginAudio();
        let key = <i32>event.key;
        if (key == KEY_SPACE) {
            return true;
        }
        let lane = this.laneForKey(key);
        if (lane >= 0) {
            this.press(lane);
            return true;
        }
        return false;
    }

    override pointerDown(event: PointerEvent): void {
        this.beginAudio();
        let lanes = this.level >= 2 ? 4 : 2;
        let width = this.width > 0 ? this.width : 390;
        let lane = <i32>Math.floor((event.position.x / width) * lanes);
        if (lane < 0) {
            lane = 0;
        }
        if (lane >= lanes) {
            lane = lanes - 1;
        }
        this.press(lane);
        event.hit();
    }
}
