import { AudioProcessor, AudioStreamReader } from "rive/audio";
import { Snapshot } from "rive/shared";

// The whole mix lives in this processor: one AudioStreamReader per stem
// (contract: [sky, lead, musician 0, musician 1, ...]), per-stem gains, and a
// clock counted in frames actually consumed so it is locked to the audio
// played. Main lane reads EngineState; it writes targets through EngineKnobs.

// Stem slot order in `readers`: 0 sky pad, 1 lead, 2 + i musician i.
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
    // A reader that cannot fill a block but holds a partial ring stays
    // !ended forever (the gate never issues a short read). If its queued
    // bytes have not changed for half a second it is finished — the stems
    // differ by decoder padding, so post-song one reader can sit there
    // permanently and stall every block.
    starve: StaticArray<f64> = new StaticArray<f64>(MAX_STEMS);
    lastUsed: StaticArray<f64> = new StaticArray<f64>(MAX_STEMS);
    drained: StaticArray<f64> = new StaticArray<f64>(MAX_STEMS);
    barIndex: i64 = -1;
    pausedNow: bool = false;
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
            this.gains[i] = i == 0 ? 0.9 : i == 1 ? 1.0 : 0.0;
        }
        this.out.state = 1;
        this.out.sampleRate = sampleRate;
        this.state!.publish(this.out);
    }

    rampStep(): f64 {
        return 1 / Math.max(1, RAMP_SECONDS * this.sampleRate);
    }

    // Frames every reader can supply right now, floored across stems. Uses the
    // ring's queued bytes; stems that have ended do not block the count.
    available(frames: i32): bool {
        for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
            let reader = this.readers[i];
            if (reader.ended || this.drained[i] > 0) {
                continue;
            }
            if (reader.ring.used < frames * this.channels * 4) {
                return false;
            }
        }
        return true;
    }

    // Mark readers whose ring has not changed for half a second as drained:
    // they still get read (their tail plays) but no longer block the gate.
    starveCheck(frames: i32): void {
        for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
            let reader = this.readers[i];
            if (reader.ended || this.drained[i] > 0) {
                continue;
            }
            let used = <f64>reader.ring.used;
            if (used < frames * this.channels * 4 && used == this.lastUsed[i]) {
                this.starve[i] += frames;
                if (this.starve[i] >= this.sampleRate * 0.5) {
                    this.drained[i] = 1;
                }
            } else {
                this.starve[i] = 0;
                this.lastUsed[i] = used;
            }
        }
    }

    allEnded(): bool {
        for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
            if (!this.readers[i].ended && this.drained[i] <= 0) {
                return false;
            }
        }
        return this.readers.length > 0;
    }

    pullTargets(): void {
        if (this.knobs != null) {
            this.knobs.latestInto(this.targets);
        }
        // Sky and lead take their targets at once; musician stems wait for
        // the next bar line (applyBarTargets moves them into effTarget).
        this.effTarget[0] = this.targets.sky;
        this.effTarget[1] = this.targets.lead;
    }

    applyBarTargets(): void {
        if (this.targets.barFrames <= 0) {
            for (let i = 2; i < this.readers.length && i < MAX_STEMS; i++) {
                this.effTarget[i] = this.targets.musicianTarget(i - 2);
            }
            return;
        }
        let bar = <i64>Math.floor(this.songFrames / this.targets.barFrames);
        if (this.barIndex < 0) {
            this.barIndex = bar;
            for (let i = 2; i < this.readers.length && i < MAX_STEMS; i++) {
                this.effTarget[i] = this.targets.musicianTarget(i - 2);
            }
        } else if (bar != this.barIndex) {
            this.barIndex = bar;
            for (let i = 2; i < this.readers.length && i < MAX_STEMS; i++) {
                this.effTarget[i] = this.targets.musicianTarget(i - 2);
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
        this.starveCheck(frames);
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
                let got = this.readers[i].readInto(this.scratch[i], frames);
                if (got < frames && !this.readers[i].ended && this.drained[i] <= 0) {
                    this.shorts++;
                    for (let s = got * this.channels; s < count; s++) {
                        this.scratch[i][s] = 0;
                    }
                }
            }
            for (let f = 0; f < frames; f++) {
                for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                    this.gains[i] += (this.effTarget[i] - this.gains[i]) * step;
                }
                for (let c = 0; c < this.channels; c++) {
                    let sample = 0.0;
                    for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                        sample += this.scratch[i][f * this.channels + c] * this.gains[i];
                    }
                    out[f * this.channels + c] = limit(sample * MASTER);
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
