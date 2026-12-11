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
}

export class EngineArgs {
    readers: Array<AudioStreamReader> = [];
    knobs: Snapshot<EngineKnobs>? = null;
    state: Snapshot<EngineState>? = null;
}

const MAX_STEMS = 8;
const RAMP_SECONDS = 0.03; // 30 ms gain ramps: no clicks
const MASTER = 0.9;        // headroom so the mixed sum never clips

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
    barIndex: i64 = -1;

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
            if (reader.ended) {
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
            if (!this.readers[i].ended) {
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

    override process(out: StaticArray<f32>, frames: i32, startFrame: f64): void {
        let count = frames * this.channels;
        this.pullTargets();
        if (!this.available(frames) && !this.allEnded()) {
            // A stem has not caught up: silence, and nothing is consumed, so
            // no stem can slip against the others.
            for (let i = 0; i < count; i++) {
                out[i] = 0;
            }
            this.stalls++;
        } else if (this.allEnded()) {
            for (let i = 0; i < count; i++) {
                out[i] = 0;
            }
            this.out.ended = 1;
        } else {
            let step = this.rampStep();
            for (let i = 0; i < this.readers.length && i < MAX_STEMS; i++) {
                let got = this.readers[i].readInto(this.scratch[i], frames);
                if (got < frames && !this.readers[i].ended) {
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
                    out[f * this.channels + c] = <f32>(sample * MASTER);
                }
            }
            this.songFrames += frames;
            this.applyBarTargets();
        }
        this.out.songFrames = this.songFrames;
        this.out.stalls = this.stalls;
        this.out.shorts = this.shorts;
        this.state!.publish(this.out);
    }
}
