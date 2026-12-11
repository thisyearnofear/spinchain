import { AudioProcessor } from "rive/audio";
import { Snapshot } from "rive/shared";

export class SongState {
    framesRendered: f64 = 0;
    sampleRate: f64 = 0;
    blocks: f64 = 0;
    maxFrames: f64 = 0;
    lastBeatFrame: f64 = -1;
    beatIndex: f64 = 0;
    bpm: f64 = 0;
}

export class Metronome extends AudioProcessor<Snapshot<SongState>> {
    state: Snapshot<SongState>? = null;
    out: SongState = new SongState();
    rate: f64 = 0;
    channels: i32 = 2;
    // Song clock zero = the first frame this processor renders, counted
    // locally. (`startFrame` is the engine clock, a nonzero offset.)
    frames: f64 = 0;
    nextBeat: f64 = 0;   // song frame of next beat
    beatIndex: i32 = 0;
    clickFrame: f64 = -1;
    clickAmp: f32 = 0;
    clickPhase: f64 = 0;
    bassPhase: f64 = 0;
    bassFreq: f64 = 55.0;
    bassEnv: f64 = 0;
    blocks: i32 = 0;

    override init(sampleRate: f64, maxFrames: i32, channels: i32, state: Snapshot<SongState>): void {
        this.state = state;
        this.rate = sampleRate;
        this.channels = channels;
        this.out.sampleRate = sampleRate;
        this.out.maxFrames = maxFrames;
    }

    override process(out: StaticArray<f32>, frames: i32, startFrame: f64): void {
        let rate = this.rate;
        let ch = this.channels;
        for (let i = 0; i < frames; i++) {
            let f = this.frames;
            if (f >= this.nextBeat) {
                // Beat index: 0..15 at 120 BPM (0.5 s), then 150 BPM (0.4 s).
                let b = this.beatIndex;
                this.clickFrame = f;
                this.clickAmp = b % 4 == 0 ? 0.8 : 0.5;
                this.bassFreq = b % 2 == 0 ? 55.0 : 82.407;
                this.bassEnv = 1.0;
                this.nextBeat = f + rate * (b >= 15 ? 0.4 : 0.5);
                this.beatIndex = b + 1;
                this.out.lastBeatFrame = f;
                this.out.beatIndex = b;
                this.out.bpm = b >= 15 ? 150.0 : 120.0;
            }
            let age = f - this.clickFrame;
            let click = 0.0;
            if (age >= 0 && age < rate * 0.2) {
                this.clickPhase += 2 * Math.PI * 1000 / rate;
                click = Math.sin(this.clickPhase) * Math.exp(-age / (rate * 0.02)) * this.clickAmp;
            }
            this.bassPhase += 2 * Math.PI * this.bassFreq / rate;
            this.bassEnv *= Math.exp(-1 / (rate * 0.3));
            let bass = Math.sin(this.bassPhase) * 0.22 * this.bassEnv;
            let s = <f32>(click + bass);
            for (let c = 0; c < ch; c++) {
                out[i * ch + c] = s;
            }
            this.frames = f + 1;
        }
        this.blocks++;
        this.out.framesRendered = this.frames;
        this.out.blocks = this.blocks;
        this.state!.publish(this.out);
    }
}

