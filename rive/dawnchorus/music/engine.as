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
// Timbre tables indexed by kind * SYNTH_PARTIALS + partial; the audio thread
// reads these, never an array literal (which would allocate in the block).
//   kind 0 warm bell: inharmonic 2.76/5.4; kind 1 music box: high metallic;
//   kind 2 soft brass: harmonic series.
const SPEC_RATIO: StaticArray<f64> = [
    1.0, 2.76, 5.4, 0.0, 0.0,
    1.0, 3.99, 9.17, 15.6, 0.0,
    1.0, 2.0, 3.0, 4.0, 5.0,
];
const SPEC_AMP: StaticArray<f64> = [
    1.0, 0.42, 0.16, 0.0, 0.0,
    1.0, 0.32, 0.15, 0.05, 0.0,
    1.0, 0.55, 0.34, 0.2, 0.11,
];
const SPEC_DECAY: StaticArray<f64> = [
    1.5, 0.6, 0.25, 1.0, 1.0,
    2.4, 1.1, 0.5, 0.2, 1.0,
    0.9, 0.7, 0.55, 0.45, 0.4,
];
const RAMP_SECONDS = 0.03; // 30 ms gain ramps: no clicks
const CLICK_SECONDS = 0.008;
const CLICK_HZ = 2350;
const MASTER = 0.55;        // full-chorus render peaks ~-1.3 dBFS; the knee catches ramp overlaps
const KNEE = 0.891;        // -1 dBFS; above this a soft limiter squeezes gain-ramp overlap

// Soft-knee limiter: passthrough below -1 dBFS, then asymptotically toward
// full scale, so two ramps crossing can never hard-clip.
function limit(sample: f64): f32 {
    if (sample > KNEE) {
        return <f32>(KNEE + (sample - KNEE) / (1 + (sample - KNEE) / (1 - KNEE)));
    }
    if (sample < -KNEE) {
        return <f32>(-KNEE + (sample + KNEE) / (1 - (sample + KNEE) / (1 - KNEE)));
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
    startVoice(pitch: f64, vel: f64, len: f64): void {
        let slot = this.synthNext;
        this.synthNext = (this.synthNext + 1) % SYNTH_VOICES;
        this.synthOn[slot] = true;
        this.synthFreq[slot] = 440.0 * Math.pow(2, (pitch - 69) / 12);
        this.synthAge[slot] = 0;
        this.synthVel[slot] = vel;
        this.synthLen[slot] = len;
        this.synthKind[slot] = this.voiceKind;
        this.noiseSeed = this.noiseSeed * 1664525 + 1013904223;
        this.synthDetune[slot] = 1.0 + ((<f64>(this.noiseSeed % 1000) / 1000) - 0.5) * 0.008;
        for (let p = 0; p < SYNTH_PARTIALS; p++) {
            this.synthPhase[slot * SYNTH_PARTIALS + p] = 0;
        }
    }




    partialSpec(kind: i32, index: i32): f64 {
        return SPEC_RATIO[<i32>Math.min(2, Math.max(0, kind)) * SYNTH_PARTIALS + index];
    }

    partialAmp(kind: i32, index: i32): f64 {
        return SPEC_AMP[<i32>Math.min(2, Math.max(0, kind)) * SYNTH_PARTIALS + index];
    }

    partialDecay(kind: i32, index: i32): f64 {
        return SPEC_DECAY[<i32>Math.min(2, Math.max(0, kind)) * SYNTH_PARTIALS + index];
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
                voice += noise * nenv * (kind == 1 ? 0.30 : kind == 2 ? 0.08 : 0.22);
            }
            sample += voice * env * tail * this.synthVel[v] * 0.34;
            this.synthAge[v] = age + invRate;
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
                this.startVoice(this.targets.pitchA, this.targets.velA, this.targets.lenA);
            }
        }
        if (this.targets.seqB != this.lastSeqB) {
            this.lastSeqB = this.targets.seqB;
            if (this.targets.pitchB > 0) {
                this.startVoice(this.targets.pitchB, this.targets.velB, this.targets.lenB);
            }
        }
        this.voiceKind = this.targets.voice;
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
            for (let f = 0; f < frames; f++) {
                for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                    this.gains[i] += (this.effTarget[i] - this.gains[i]) * step;
                }
                let synth = this.synthFrame();
                for (let c = 0; c < this.channels; c++) {
                    let sample = 0.0;
                    for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                        sample += this.scratch[i][f * this.channels + c] * this.gains[i];
                    }
                    out[f * this.channels + c] = limit((sample + synth) * MASTER);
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
