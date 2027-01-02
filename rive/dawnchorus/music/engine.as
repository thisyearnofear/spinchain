import { AudioProcessor, AudioStreamReader } from "rive/audio";
import { Snapshot } from "rive/shared";

// The whole mix lives in this processor: one AudioStreamReader per stem
// (contract: [sky, musician 0, musician 1, ...]), per-stem gains, and a
// clock counted in frames actually consumed so it is locked to the audio
// played. Main lane reads EngineState; it writes targets through EngineKnobs.

// Stem slot order in `readers`: 0 sky pad, 1 + i musician i. The lead is
// not a stem: it is synthesised live from the trigger knobs, so a hit causes
// the sound and a miss is silence.
export class EngineKnobs {
    sky: f64 = 0.9;
    lead: f64 = 1.0;
    m0: f64 = 0;
    m1: f64 = 0;
    m2: f64 = 0;
    m3: f64 = 0;
    m4: f64 = 0;
    m5: f64 = 0;
    // Musician gain changes only take at bar lines. barFrames = bar length in
    // output frames (0 disables the gate).
    barFrames: f64 = 0;
    // Pause: output silence and do not consume the readers, so the song clock
    // (songFrames) freezes. On release the engine plays a one-bar count-in of
    // synthesised clicks, then continues from the same frame.
    paused: f64 = 0;
    // Click track: 1 = a synthesised click on every beat (calibrate, how-to).
    // clickFrames = beat length in output frames.
    click: f64 = 0;
    clickFrames: f64 = 0;
    // Count-in: the first `introFrames` of consumed song get synthesised
    // ticks every `clickFrames`, replacing the clicks the removed lead stem
    // used to carry. Only processor streams set this; howto/sync leave it 0.
    introFrames: f64 = 0;
    // Bit i set when stream i has queued every frame it will ever decode
    // (AudioStream.ended on the main lane). A queued reader may return a
    // short read for its last partial block — that is a tail, not a stall.
    queuedEndMask: f64 = 0;
    // Live lead synth: the road is the score, so the melody is not a stem —
    // every judged hit sounds its pitch here. The game increments the seq,
    // writing pitch (midi), velocity and length (seconds) alongside; two
    // slots cover a chord struck in one frame. voice picks the timbre
    // (0 warm bell, 1 music box, 2 soft brass) once per song.
    seqA: f64 = 0;
    pitchA: f64 = 0;
    velA: f64 = 0;
    lenA: f64 = 0;
    seqB: f64 = 0;
    pitchB: f64 = 0;
    velB: f64 = 0;
    lenB: f64 = 0;
    voice: f64 = 0;
    // Percussion triggers, separate from the lead's A/B slots so a chord or
    // a wake flourish can never erase a drum hit. leftSeq/rightSeq count
    // judged player strokes (low lanes left, high lanes right) with the
    // same velocity the lead got; castSeq/lightSeq count Dawnwave casts
    // (any wave / First Light); bridgeStart is the consumed-frame index
    // where the route 1 opening groove may begin (0 = no bridge). A seq
    // returning to 0 is a reset, never a trigger.
    leftSeq: f64 = 0;
    rightSeq: f64 = 0;
    leftVel: f64 = 0;
    rightVel: f64 = 0;
    castSeq: f64 = 0;
    lightSeq: f64 = 0;
    // First Light live remix. firstLight (0/1) is the active four-second
    // layer; remixTail (0..1) is the release tail left to resolve it.
    firstLight: f64 = 0;
    remixTail: f64 = 0;
    // First Light release tail: a soft answering tone that resolves the
    // extra layer back into the earned arrangement on the next subdivision.
    releaseSeq: f64 = 0;
    // Band answer voice: the player's bell is the lead, this softer plucked
    // answer sounds in the rests after a judged stroke. Its own seq keeps a
    // chord or drum hit from swallowing it.
    answerSeq: f64 = 0;
    answerPitch: f64 = 0;
    answerVel: f64 = 0;
    answerLen: f64 = 0;
    bridgeStart: f64 = 0;

    musicianTarget(i: i32): f64 {
        if (i == 0) return this.m0;
        if (i == 1) return this.m1;
        if (i == 2) return this.m2;
        if (i == 3) return this.m3;
        if (i == 4) return this.m4;
        return this.m5;
    }

    setMusician(i: i32, value: f64): void {
        if (i == 0) this.m0 = value;
        else if (i == 1) this.m1 = value;
        else if (i == 2) this.m2 = value;
        else if (i == 3) this.m3 = value;
        else if (i == 4) this.m4 = value;
        else this.m5 = value;
    }
}

export class EngineState {
    state: f64 = 0; // 0 idle, 1 playing, 2 failed
    sampleRate: f64 = 0;
    songFrames: f64 = 0; // frames actually consumed from every stem
    stalls: f64 = 0;     // blocks output silent because a reader had not caught up
    shorts: f64 = 0;     // reads that came back short despite the gate
    ended: f64 = 0;      // 1 once every stem has played out
    paused: f64 = 0;     // 1 while the paused knob holds the mix frozen
    counting: f64 = 0;   // 1 while a resume count-in of clicks is playing
    clicksLeft: f64 = 0; // beat clicks remaining in the count-in
    clickPhase: f64 = 0; // position inside the current beat, 0..1 (1 = the click)
}

export class EngineArgs {
    readers: Array<AudioStreamReader> = [];
    knobs: Snapshot<EngineKnobs>? = null;
    state: Snapshot<EngineState>? = null;
}

const MAX_STEMS = 8;
const SYNTH_VOICES = 8;
const SYNTH_PARTIALS = 5;
const PERC_SLOTS = 6;
// Timbre tables indexed by kind * SYNTH_PARTIALS + partial; the audio thread
// reads these, never an array literal (which would allocate in the block).
//   kind 0 warm bell: inharmonic 2.76/5.4; kind 1 music box: high metallic;
//   kind 2 soft brass: harmonic series; kind 3 band answer: a dry, shorter
//   wood-and-glass pluck that sits beside the player's bell, never over it.
const SPEC_RATIO: StaticArray<f64> = [
    1.0, 2.76, 5.4, 0.0, 0.0,
    1.0, 3.99, 9.17, 15.6, 0.0,
    1.0, 2.0, 3.0, 4.0, 5.0,
    1.0, 2.0, 3.0, 4.0, 0.0,
];
const SPEC_AMP: StaticArray<f64> = [
    1.0, 0.42, 0.16, 0.0, 0.0,
    1.0, 0.32, 0.15, 0.05, 0.0,
    1.0, 0.55, 0.34, 0.2, 0.11,
    1.0, 0.28, 0.12, 0.05, 0.0,
];
const SPEC_DECAY: StaticArray<f64> = [
    1.05, 0.46, 0.20, 1.0, 1.0,
    2.4, 1.1, 0.5, 0.2, 1.0,
    0.9, 0.7, 0.55, 0.45, 0.4,
    0.42, 0.20, 0.11, 0.06, 1.0,
];
const RAMP_SECONDS = 0.03; // 30 ms gain ramps: no clicks
const CLICK_SECONDS = 0.008;
const CLICK_HZ = 2350;
const MASTER = 0.55;        // mix headroom; the knee catches ramp and percussion overlaps
const KNEE = 0.72;         // below this the mix passes through untouched
const CEILING = 0.84;      // the asymptote the soft limiter squeezes toward

// Soft-knee limiter: passthrough below the knee, then asymptotically toward
// CEILING, so two ramps crossing can never hard-clip.
function limit(sample: f64): f32 {
    if (sample > KNEE) {
        return <f32>(KNEE + (sample - KNEE) / (1 + (sample - KNEE) / (CEILING - KNEE)));
    }
    if (sample < -KNEE) {
        return <f32>(-KNEE + (sample + KNEE) / (1 - (sample + KNEE) / (CEILING - KNEE)));
    }
    return <f32>sample;
}

export class Engine extends AudioProcessor<EngineArgs> {
    knobs: Snapshot<EngineKnobs>? = null;
    state: Snapshot<EngineState>? = null;
    out: EngineState = new EngineState();
    targets: EngineKnobs = new EngineKnobs();
    readers: Array<AudioStreamReader> = [];
    scratch: Array<StaticArray<f32>> = [];
    gains: StaticArray<f64> = new StaticArray<f64>(MAX_STEMS);
    effTarget: StaticArray<f64> = new StaticArray<f64>(MAX_STEMS);
    channels: i32 = 2;
    sampleRate: f64 = 0;
    songFrames: f64 = 0;
    stalls: f64 = 0;
    shorts: f64 = 0;
    endedAll: bool = false;
    barIndex: i64 = -1;
    pausedNow: bool = false;
    // Lead synth voices (round-robin polyphony).
    synthOn: StaticArray<bool> = new StaticArray<bool>(SYNTH_VOICES);
    synthFreq: StaticArray<f64> = new StaticArray<f64>(SYNTH_VOICES);
    synthAge: StaticArray<f64> = new StaticArray<f64>(SYNTH_VOICES);
    synthVel: StaticArray<f64> = new StaticArray<f64>(SYNTH_VOICES);
    synthLen: StaticArray<f64> = new StaticArray<f64>(SYNTH_VOICES);
    synthKind: StaticArray<f64> = new StaticArray<f64>(SYNTH_VOICES);
    synthDetune: StaticArray<f64> = new StaticArray<f64>(SYNTH_VOICES);
    synthPhase: StaticArray<f64> = new StaticArray<f64>(SYNTH_VOICES * SYNTH_PARTIALS);
    synthNext: i32 = 0;
    lastSeqA: f64 = 0;
    lastSeqB: f64 = 0;
    voiceKind: f64 = 0;
    noiseSeed: u32 = 22222;
    // Percussion bank: five slots beside the lead voices — 0 low drum
    // (left strokes), 1 rim (right strokes), 2 seed shaker (flock groove),
    // 3 bass (whale groove), 4 cast bloom (Dawnwave / First Light). All
    // state is preallocated.
    percPhase: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS);
    percStep: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS);
    percAmp: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS);
    percDecay: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS);
    percAtk: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS);   // attack samples left
    percAtkInv: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS); // 1/attack length
    percLast: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS);  // last mixed sample
    percCarry: StaticArray<f64> = new StaticArray<f64>(PERC_SLOTS); // tail to fade out on retrigger
    percFloor: f64 = 0;      // slot 0's glide floor step (103 Hz)
    percGlide: f64 = 0;      // per-sample pitch-glide factor (precomputed)
    percPrevNoise: f64 = 0;  // shaker's previous LCG noise sample
    percSeed: u32 = 0;       // shaker LCG — independent of the lead's noiseSeed
    lastLeftSeq: f64 = 0;
    lastRightSeq: f64 = 0;
    lastCastSeq: f64 = 0;
    lastLightSeq: f64 = 0;
    lastReleaseSeq: f64 = 0;
    lastAnswerSeq: f64 = 0;
    // Opening groove + live remix (route 1 only): 16th-note edges counted on
    // the consumed frame clock, so pauses and stalls freeze the band with the
    // song. First Light schedules a fill on the next 8th subdivision and a
    // resolving tone on the next 8th after release; duck thins the backing
    // briefly so the fill and earned parts open into space.
    bridgeIndex: i64 = 0;
    bridgeEdge: f64 = 0;   // consumed-frame index of the next edge
    bridgeLive: bool = false;
    fillPending: bool = false;
    fillStage: i32 = 0;
    releasePending: bool = false;
    duck: f64 = 0;

    resumeLeft: f64 = 0; // output frames of count-in clicks before stems resume
    clickPos: f64 = 0;   // output frames until the next click
    clickEnv: f64 = 0;   // click tail samples still ringing
    beatClick: f64 = 0;  // position inside the beat for the phase readout

    override init(sampleRate: f64, maxFrames: i32, channels: i32, args: EngineArgs): void {
        this.sampleRate = sampleRate;
        this.channels = channels;
        this.readers = args.readers;
        this.knobs = args.knobs;
        this.state = args.state;
        this.targets = new EngineKnobs();
        for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
            this.scratch.push(new StaticArray<f32>(maxFrames * channels));
            this.gains[i] = i == 0 ? 0.9 : 0.0;
        }
        // Percussion constants that need the output rate: the low drum's
        // 103 Hz glide floor and the ~24 ms pitch-glide factor.
        this.percFloor = 6.2831853 * 103.0 / sampleRate;
        this.percGlide = Math.exp(-1 / (0.024 * sampleRate));
        this.out.state = 1;
        this.out.sampleRate = sampleRate;
        this.state!.publish(this.out);
    }

    rampStep(): f64 {
        return 1 / Math.max(1, RAMP_SECONDS * this.sampleRate);
    }

    // The player's instrument. Additive voices whose partials, decays and
    // attack shape the per-route timbre; a strike transient of noise at the
    // head; every voice detuned a fraction of a percent so repeated notes
    // shimmer instead of stacking.
    startVoice(pitch: f64, vel: f64, len: f64, kind: f64): void {
        let slot = this.synthNext;
        this.synthNext = (this.synthNext + 1) % SYNTH_VOICES;
        this.synthOn[slot] = true;
        this.synthFreq[slot] = 440.0 * Math.pow(2, (pitch - 69) / 12);
        this.synthAge[slot] = 0;
        this.synthVel[slot] = vel;
        this.synthLen[slot] = len;
        this.synthKind[slot] = kind;
        this.noiseSeed = this.noiseSeed * 1664525 + 1013904223;
        this.synthDetune[slot] = 1.0 + ((<f64>(this.noiseSeed % 1000) / 1000) - 0.5) * 0.008;
        for (let p = 0; p < SYNTH_PARTIALS; p++) {
            this.synthPhase[slot * SYNTH_PARTIALS + p] = 0;
        }
    }




    partialSpec(kind: i32, index: i32): f64 {
        return SPEC_RATIO[<i32>Math.min(3, Math.max(0, kind)) * SYNTH_PARTIALS + index];
    }

    partialAmp(kind: i32, index: i32): f64 {
        return SPEC_AMP[<i32>Math.min(3, Math.max(0, kind)) * SYNTH_PARTIALS + index];
    }

    partialDecay(kind: i32, index: i32): f64 {
        return SPEC_DECAY[<i32>Math.min(3, Math.max(0, kind)) * SYNTH_PARTIALS + index];
    }

    synthFrame(): f64 {
        let sample = 0.0;
        let invRate = 1 / this.sampleRate;
        for (let v = 0; v < SYNTH_VOICES; v++) {
            if (!this.synthOn[v]) {
                continue;
            }
            let age = this.synthAge[v];
            let kind = <i32>this.synthKind[v];
            let len = this.synthLen[v];
            // Brass holds for the note length then releases over 70 ms; the
            // percussive voices ring their natural decay regardless.
            var tail = 1.0;
            if (kind == 2) {
                if (age > len) {
                    let rel = (age - len) / 0.07;
                    if (rel >= 1) {
                        this.synthOn[v] = false;
                        continue;
                    }
                    tail = 1 - rel;
                }
            } else if (age > 3.0) {
                this.synthOn[v] = false;
                continue;
            }
            // Attack: bells are near-instant, brass swells over 25 ms.
            let attack = kind == 2 ? 0.025 : 0.002;
            var env = age < attack ? age / attack : 1.0;
            let freq = this.synthFreq[v] * this.synthDetune[v];
            var voice = 0.0;
            for (let p = 0; p < SYNTH_PARTIALS; p++) {
                let ratio = this.partialSpec(kind, p);
                if (ratio <= 0) {
                    continue;
                }
                let idx = v * SYNTH_PARTIALS + p;
                let decay = this.partialDecay(kind, p);
                let amp = this.partialAmp(kind, p) * Math.exp(-age / decay);
                voice += amp * Math.sin(this.synthPhase[idx]);
                this.synthPhase[idx] += 6.2831853 * freq * ratio * invRate;
                if (this.synthPhase[idx] > 6.2831853) {
                    this.synthPhase[idx] -= 6.2831853;
                }
            }
            // Strike transient: a few ms of noise at the head.
            if (age < 0.006) {
                this.noiseSeed = this.noiseSeed * 1664525 + 1013904223;
                let noise = (<f64>(this.noiseSeed % 2000) / 1000 - 1.0);
                let nenv = 1 - age / 0.006;
                voice += noise * nenv * (kind == 1 ? 0.30 : kind == 2 ? 0.08 : 0.15);
            }
            sample += voice * env * tail * this.synthVel[v] * 0.34;
            this.synthAge[v] = age + invRate;
        }
        return sample;
    }

    // Start a percussion voice: zeroed phase, a phase step for the target
    // pitch, the strike gain and a per-sample exponential decay factor.
    // The short attack fade keeps a retrigger from clicking against the
    // tail still ringing in the slot (longer on bass/seed where a head
    // transient would read as a pop).
    strike(slot: i32, hz: f64, gain: f64, tau: f64): void {
        this.percPhase[slot] = 0;
        this.percStep[slot] = 6.2831853 * hz / this.sampleRate;
        this.percAmp[slot] = gain;
        this.percDecay[slot] = Math.exp(-1 / (tau * this.sampleRate));
        let atk = slot == 5 ? 0.30 : slot == 2 || slot == 3 ? 0.001 : 0.0005;
        let atkSamples = Math.max(1, atk * this.sampleRate);
        this.percAtk[slot] = atkSamples;
        this.percAtkInv[slot] = 1 / atkSamples;
        // Fade the still-ringing tail of the previous strike out over the
        // attack instead of cutting it mid-cycle.
        this.percCarry[slot] = this.percLast[slot];
        if (slot == 2) {
            this.percPrevNoise = 0;
        }
    }

    // Route 1's arrangement conductor. Called on 16th-note edges counted from
    // the bridge start on the consumed frame clock, so it stays locked to the
    // stems through stalls and pauses. Two players keep two different jobs:
    //   flock (m0 / slot 2): syncopated 16th seed shaker with rests, ghost
    //     notes and a phrase-end roll, yielding to the recorded drums at bar 16;
    //   whale (m1 / slots 5 + 3): a soft breath that swells across beats 1-3,
    //     then a low tail stroke on the beat-4 accent (bar B keeps a half-time
    //     answer, with space around it), yielding to the recorded bass at bar 24.
    // While First Light is active an extra offbeat shimmer and bass answer sit
    // on top; the release tail fades a soft shaker out as the layer resolves.
    arrangeBeat(index: i64): void {
        let step = <i32>(index % 16);
        let bar = <i32>(index / 16);
        let active = this.targets.firstLight > 0.5;
        let tail = Math.min(1.0, Math.max(0.0, this.targets.remixTail));
        let barPhase = bar % 4;
        // First Light's fill answers on the next 8th subdivision (every even
        // 16th edge on this grid): a rim pickup with shaker grace notes. The
        // backing ducks underneath it for half a second (see process).
        if (this.fillPending && (step % 2 == 0)) {
            this.fillPending = false;
            this.fillStage = 3;
            this.strike(1, 392.0, 0.13, 0.024);
            this.strike(2, 0, 0.060, 0.020);
        } else if (this.fillStage > 0) {
            let g = this.fillStage == 3 ? 0.075 : this.fillStage == 2 ? 0.055 : 0.040;
            if (this.fillStage == 2) {
                this.strike(1, 392.0, 0.070, 0.022);
            }
            this.strike(2, 0, g, 0.018);
            this.fillStage -= 1;
        }
        // Release resolves on the next 8th subdivision with a soft fifth.
        if (this.releasePending && (step % 2 == 0)) {
            this.releasePending = false;
            this.strike(4, 164.81, 0.09, 0.34);
        }
        // ---- Flock: syncopated 16th seed shaker, different each bar ----
        if (bar < 16 && this.targets.m0 > 0.0) {
            let g = this.targets.m0
                * Math.min(1.0, Math.max(0, <f64>(16 * 16 - index)) / 8.0);
            if (barPhase == 0) {
                if (step == 2 || step == 10) this.strike(2, 0, 0.062 * g, 0.022);
                if (step == 6) this.strike(2, 0, 0.074 * g, 0.022);
                if (step == 14) this.strike(2, 0, 0.086 * g, 0.024);
                if (step == 7 || step == 15) this.strike(2, 0, 0.030 * g, 0.018);
            } else if (barPhase == 1) {
                if (step == 2) this.strike(2, 0, 0.060 * g, 0.022);
                if (step == 5) this.strike(2, 0, 0.038 * g, 0.018);
                if (step == 6) this.strike(2, 0, 0.072 * g, 0.022);
                if (step == 9) this.strike(2, 0, 0.044 * g, 0.020);
                if (step == 10) this.strike(2, 0, 0.058 * g, 0.022);
                if (step == 13 || step == 14) this.strike(2, 0, 0.042 * g, 0.018);
                if (step == 15) this.strike(2, 0, 0.070 * g, 0.022);
            } else if (barPhase == 2) {
                if (step == 2 || step == 10) this.strike(2, 0, 0.064 * g, 0.022);
                if (step == 5 || step == 6) this.strike(2, 0, 0.048 * g, 0.020);
                if (step == 12) this.strike(2, 0, 0.056 * g, 0.022);
                if (step == 14) this.strike(2, 0, 0.080 * g, 0.024);
                if (step == 15) this.strike(2, 0, 0.034 * g, 0.018);
            } else {
                // Phrase-end roll: 16th pickups climb into the next phrase.
                if (step == 2 || step == 10) this.strike(2, 0, 0.062 * g, 0.022);
                if (step == 6) this.strike(2, 0, 0.070 * g, 0.022);
                if (step >= 12) {
                    let roll = 0.034 + 0.012 * <f64>(step - 12);
                    this.strike(2, 0, roll * g, 0.018);
                }
            }
        }
        // ---- Whale: breath across beats 1-3, tail stroke on the accent ----
        if (bar < 24 && this.targets.m1 > 0.0) {
            let g = this.targets.m1
                * Math.min(1.0, Math.max(0, <f64>(24 * 16 - index)) / 8.0);
            if (bar % 2 == 0) {
                if (step == 0) {
                    // The breath is a long low swell, not a struck note.
                    this.strike(5, (bar % 4 == 0) ? 55.0 : 82.4069, 0.170 * g, 1.05);
                }
                if (step == 12) {
                    // Tail stroke lands on the beat-4 accent as the breath lands.
                    this.strike(3, 55.0, 0.175 * g, 0.28);
                }
                if (step == 6) {
                    this.strike(3, 82.4069, 0.085 * g, 0.22);
                }
            } else {
                // Second bar leaves the downbeat open and answers late.
                if (step == 8) this.strike(3, 82.4069, 0.130 * g, 0.24);
                if (step == 14) this.strike(3, 55.0, 0.165 * g, 0.28);
            }
        }
        // ---- First Light active layer: offbeat shimmer + bass reply ----
        if (active) {
            if (step == 3 || step == 7 || step == 11 || step == 15) {
                this.strike(2, 0, 0.046, 0.016);
            }
            if (step == 6 || step == 14) {
                this.strike(3, 82.4069, 0.072, 0.16);
            }
            if (bar % 2 == 1 && step == 9) {
                this.strike(1, 392.0, 0.058, 0.022);
            }
        }
        // The release tail keeps only a quiet shaker thread, then nothing.
        if (tail > 0.0 && !active && (step == 2 || step == 10)) {
            this.strike(2, 0, (0.022 + 0.026 * tail), 0.020);
        }
    }

    // The percussion mix for one output frame. Inactive slots cost a single
    // amplitude check; active ones decay by multiplication, never exp.
    percussionFrame(): f64 {
        var sample = 0.0;
        for (let i = 0; i < PERC_SLOTS; i++) {
            var amp = this.percAmp[i];
            if (amp < 0.0001) {
                this.percLast[i] = 0;
                this.percCarry[i] = 0;
                continue;
            }
            var env = 1.0;
            if (this.percAtk[i] > 0) {
                env = 1.0 - this.percAtk[i] * this.percAtkInv[i];
                this.percAtk[i] -= 1;
            }
            var voice = 0.0;
            if (i == 2) {
                // Seed shaker: differentiated LCG noise on its own seed.
                this.percSeed = this.percSeed * 1664525 + 1013904223;
                let noise = <f64>(this.percSeed % 2000) / 1000.0 - 1.0;
                voice = (noise - this.percPrevNoise) * 0.65;
                this.percPrevNoise = noise;
            } else {
                let p = this.percPhase[i];
                if (i == 0) {
                    // Low drum: 172 Hz dropping toward 103 over ~24 ms.
                    this.percStep[i] = this.percFloor
                        + (this.percStep[i] - this.percFloor) * this.percGlide;
                }
                // No phase wrap: the rim's 2.41 overtone is not periodic
                // over the fundamental's period, and strikes are short.
                // Slot 5 is the whale's breath: mostly fundamental, only a
                // touch of second harmonic so the swell stays round.
                voice = Math.sin(p)
                    + (i == 1 ? 0.45 * Math.sin(p * 2.41) : i == 5 ? 0.12 * Math.sin(p * 2.0) : 0.32 * Math.sin(p * 2.0));
                if (i == 3) {
                    voice += 0.18 * Math.sin(p * 3.0);
                }
                this.percPhase[i] = p + this.percStep[i];
            }
            this.percLast[i] = voice * amp * env + this.percCarry[i] * (1.0 - env);
            sample += this.percLast[i];
            this.percAmp[i] = amp * this.percDecay[i];
        }
        return sample;
    }

    // True once the main lane reports stream i fully queued: the reader may
    // still hold unplayed tail frames, but it will never get more.
    isQueued(i: i32): bool {
        return (<i32>this.targets.queuedEndMask & (1 << i)) != 0;
    }

    // Frames every reader can supply right now, floored across stems. Uses the
    // ring's queued bytes; stems that have ended — or queued everything —
    // do not block the count (a queued reader's last block may come back
    // short, and that is the song's tail, not a stall).
    available(frames: i32): bool {
        for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
            let reader = this.readers[i];
            if (reader.ended || this.isQueued(i)) {
                continue;
            }
            if (reader.ring.used < frames * this.channels * 4) {
                return false;
            }
        }
        return true;
    }

    allEnded(): bool {
        for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
            let reader = this.readers[i];
            if (!reader.ended && !(this.isQueued(i) && reader.ring.used == 0)) {
                return false;
            }
        }
        return this.readers.length > 0;
    }

    pullTargets(): void {
        if (this.knobs != null) {
            this.knobs.latestInto(this.targets);
        }
        // New lead triggers: a voice for every seq we have not sounded.
        if (this.targets.seqA != this.lastSeqA) {
            this.lastSeqA = this.targets.seqA;
            if (this.targets.pitchA > 0) {
                this.startVoice(this.targets.pitchA, this.targets.velA, this.targets.lenA, this.targets.voice);
            }
        }
        if (this.targets.seqB != this.lastSeqB) {
            this.lastSeqB = this.targets.seqB;
            if (this.targets.pitchB > 0) {
                this.startVoice(this.targets.pitchB, this.targets.velB, this.targets.lenB, this.targets.voice);
            }
        }
        if (this.targets.answerSeq != this.lastAnswerSeq) {
            let seq = this.targets.answerSeq;
            this.lastAnswerSeq = seq;
            if (seq > 0 && this.targets.answerPitch > 0) {
                this.startVoice(this.targets.answerPitch, this.targets.answerVel,
                    this.targets.answerLen, 3.0);
            }
        }
        this.voiceKind = this.targets.voice;
        // Percussion triggers live on their own seqs so a lead chord or a
        // wake flourish can never swallow a drum hit. Only a real stem
        // engine plays them: the click/calibration processors have no
        // readers and the game zeroes the cast seqs in click mode. A seq
        // falling back to 0 is a reset, not a hit.
        if (this.readers.length > 0 && this.targets.click <= 0) {
            if (this.targets.leftSeq != this.lastLeftSeq) {
                let seq = this.targets.leftSeq;
                this.lastLeftSeq = seq;
                if (seq > 0) {
                    this.strike(0, 172.0, 0.30 * this.targets.leftVel, 0.062);
                }
            }
            if (this.targets.rightSeq != this.lastRightSeq) {
                let seq = this.targets.rightSeq;
                this.lastRightSeq = seq;
                if (seq > 0) {
                    this.strike(1, 392.0, 0.16 * this.targets.rightVel, 0.026);
                }
            }
            if (this.targets.lightSeq != this.lastLightSeq) {
                let seq = this.targets.lightSeq;
                this.lastLightSeq = seq;
                // First Light rings the big bloom and also counts as a wave,
                // so a simultaneous castSeq edge is consumed, not doubled.
                if (this.targets.castSeq != this.lastCastSeq) {
                    this.lastCastSeq = this.targets.castSeq;
                }
                if (seq > 0) {
                    this.strike(4, 110.0, 0.255, 0.23);
                    // Thin the backing for the fill and open the active layer.
                    this.duck = 1.0;
                    if (this.targets.bridgeStart > 0) {
                        this.fillPending = true;
                    }
                }
            } else if (this.targets.castSeq != this.lastCastSeq) {
                let seq = this.targets.castSeq;
                this.lastCastSeq = seq;
                if (seq > 0) {
                    this.strike(4, 220.0, 0.125, 0.135);
                    this.duck = Math.max(this.duck, 0.55);
                }
            }
            if (this.targets.releaseSeq != this.lastReleaseSeq) {
                let seq = this.targets.releaseSeq;
                this.lastReleaseSeq = seq;
                // A soft A opens the resolution; the fifth lands on the next
                // 8th subdivision (bridged route 1) or right away elsewhere.
                // Never louder than the cast: the release resolves, not rings.
                if (seq > 0) {
                    this.strike(4, 220.0, 0.052, 0.22);
                    if (this.targets.bridgeStart > 0) {
                        this.releasePending = true;
                    } else {
                        this.strike(4, 164.81, 0.09, 0.34);
                    }
                }
            }
        }
        // Sky takes its target at once; musician stems wait for the next bar
        // line (applyBarTargets moves them into effTarget).
        this.effTarget[0] = this.targets.sky;
    }

    applyBarTargets(): void {
        if (this.targets.barFrames <= 0) {
            for (let i = 1; i < this.readers.length && i < MAX_STEMS; i++) {
                this.effTarget[i] = this.targets.musicianTarget(i - 1);
            }
            return;
        }
        let bar = <i64>Math.floor(this.songFrames / this.targets.barFrames);
        if (this.barIndex < 0) {
            this.barIndex = bar;
            for (let i = 1; i < this.readers.length && i < MAX_STEMS; i++) {
                this.effTarget[i] = this.targets.musicianTarget(i - 1);
            }
        } else if (bar != this.barIndex) {
            this.barIndex = bar;
            for (let i = 1; i < this.readers.length && i < MAX_STEMS; i++) {
                this.effTarget[i] = this.targets.musicianTarget(i - 1);
            }
        }
    }

    // A short bright tick: a high sine under a fast exponential decay.
    clickSample(): f32 {
        let len = CLICK_SECONDS * this.sampleRate;
        let t = (len - this.clickEnv) / this.sampleRate;
        if (t <= 0) {
            return 0;
        }
        return <f32>(Math.sin(6.2831853 * CLICK_HZ * t) * Math.exp(-t * 420) * 0.6);
    }

    // One beat clock drives both the continuous click track and the resume
    // count-in: clicks land on every beat boundary, and `beatClick` counts
    // frames since the last one for the phase readout.
    emitClicks(out: StaticArray<f32>, frames: i32): void {
        if (this.targets.clickFrames <= 0) {
            return;
        }
        for (let f = 0; f < frames; f++) {
            if (this.clickPos <= 0) {
                this.clickPos += this.targets.clickFrames;
                this.clickEnv = CLICK_SECONDS * this.sampleRate;
                this.beatClick = 0;
            }
            if (this.clickEnv > 0) {
                let s = this.clickSample();
                this.clickEnv -= 1;
                for (let c = 0; c < this.channels; c++) {
                    out[f * this.channels + c] += s;
                }
            }
            this.clickPos -= 1;
            this.beatClick += 1;
        }
    }

    override process(out: StaticArray<f32>, frames: i32, startFrame: f64): void {
        let count = frames * this.channels;
        this.pullTargets();
        let wasPaused = this.pausedNow;
        this.pausedNow = this.targets.paused > 0;
        this.out.paused = this.pausedNow ? 1 : 0;
        if (this.pausedNow) {
            // Frozen: silence, nothing consumed, the clock does not move.
            for (let i = 0; i < count; i++) {
                out[i] = 0;
            }
            this.out.counting = 0;
            this.out.clicksLeft = 0;
            this.publishState();
            return;
        }
        if (wasPaused) {
            // Resume: one bar of processor clicks, stems still frozen.
            this.resumeLeft = this.targets.clickFrames > 0
                ? this.targets.clickFrames * 4
                : 0;
            this.clickPos = 0;
            this.beatClick = 0;
        }
        if (this.resumeLeft > 0) {
            this.resumeLeft -= frames;
            this.out.counting = 1;
            this.out.clicksLeft = Math.max(0,
                Math.ceil(this.resumeLeft / Math.max(1, this.targets.clickFrames)));
            for (let i = 0; i < count; i++) {
                out[i] = 0;
            }
            this.emitClicks(out, frames);
            this.out.clickPhase = this.targets.clickFrames > 0
                ? this.beatClick / this.targets.clickFrames
                : 0;
            this.publishState();
            return;
        }
        this.out.counting = 0;
        this.out.clicksLeft = 0;
        if (this.endedAll || this.allEnded()) {
            this.endedAll = true;
            for (let i = 0; i < count; i++) {
                out[i] = 0;
            }
            this.out.ended = 1;
        } else if (!this.available(frames)) {
            // A stem has not caught up: silence, and nothing is consumed, so
            // no stem can slip against the others.
            for (let i = 0; i < count; i++) {
                out[i] = 0;
            }
            this.stalls++;
        } else {
            let step = this.rampStep();
            for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                let reader = this.readers[i];
                let got = reader.ended ? 0 : reader.readInto(this.scratch[i], frames);
                if (got < frames) {
                    if (!reader.ended && !this.isQueued(i)) {
                        this.shorts++;
                    }
                    // Never replay stale scratch: the tail beyond got is
                    // silence, so each stem fades out at its own length.
                    for (let s = got * this.channels; s < count; s++) {
                        this.scratch[i][s] = 0;
                    }
                }
            }
            // Route 1's opening groove starts where the count-in ends
            // (bridgeStart on the consumed-frame clock). Edges are absolute
            // frame indices — never accumulated — so a stall cannot drift
            // the drummer off the beat grid.
            if (!this.bridgeLive && this.targets.bridgeStart > 0
                && this.targets.clickFrames > 0
                && this.songFrames + frames > this.targets.bridgeStart) {
                this.bridgeLive = true;
                this.bridgeIndex = 0;
                this.bridgeEdge = this.targets.bridgeStart;
            }
            // Backing duck recovers over ~0.55 s after a cast, thinning the
            // pad and recorded stems so the fill and earned parts open into
            // space without touching the player's lead or the percussion.
            this.duck = Math.max(0, this.duck - <f64>frames / (0.55 * this.sampleRate));
            let duckGain = 1.0 - 0.26 * this.duck;
            for (let f = 0; f < frames; f++) {
                if (this.bridgeLive && this.songFrames + f >= this.bridgeEdge) {
                    this.arrangeBeat(this.bridgeIndex);
                    this.bridgeIndex += 1;
                    this.bridgeEdge = this.targets.bridgeStart
                        + <f64>this.bridgeIndex * this.targets.clickFrames * 0.25;
                }
                for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                    this.gains[i] += (this.effTarget[i] - this.gains[i]) * step;
                }
                let synth = this.synthFrame();
                let perc = this.percussionFrame();
                for (let c = 0; c < this.channels; c++) {
                    let sample = 0.0;
                    for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                        sample += this.scratch[i][f * this.channels + c] * this.gains[i];
                    }
                    out[f * this.channels + c] = limit((sample * duckGain + synth + perc) * MASTER);
                }
            }
            // Count-in ticks ride the consumed position: the frame index is
            // the song clock itself, so stalls and pauses shift the clicks
            // with the stems instead of corrupting them.
            if (this.targets.introFrames > 0 && this.targets.clickFrames > 0
                && this.songFrames < this.targets.introFrames) {
                for (let f = 0; f < frames; f++) {
                    let pos = this.songFrames + f;
                    if (pos >= this.targets.introFrames) break;
                    let beat = Math.floor(pos / this.targets.clickFrames);
                    let t = (pos - beat * this.targets.clickFrames) / this.sampleRate;
                    if (t < 0.030) {
                        let hz = beat < 6 ? 880.0 : 1320.0;
                        let tick = <f32>(0.32 * Math.sin(6.2831853 * hz * t) * Math.exp(-t * 140));
                        for (let c = 0; c < this.channels; c++) {
                            out[f * this.channels + c] += tick;
                        }
                    }
                }
            }
            this.songFrames += frames;
            this.applyBarTargets();
        }
        // The click track runs over whatever the mix produced.
        if (this.targets.click > 0) {
            this.emitClicks(out, frames);
            this.out.clickPhase = this.targets.clickFrames > 0
                ? this.beatClick / this.targets.clickFrames
                : 0;
        }
        this.publishState();
    }

    publishState(): void {
        this.out.songFrames = this.songFrames;
        this.out.stalls = this.stalls;
        this.out.shorts = this.shorts;
        this.state!.publish(this.out);
    }
}
