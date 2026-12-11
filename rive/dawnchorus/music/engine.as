import { AudioProcessor } from "rive/audio";
import { Snapshot } from "rive/shared";

// The clock Core reads (contract 3.1). A song starts with a 2-bar count-in
// before tick 0; framesAtBeatZero stays -1 until then.
export class EngineState {
    state: f64 = 0; // 0 idle, 1 playing, 2 failed
    sampleRate: f64 = 0;
    framesRendered: f64 = 0;
    framesAtBeatZero: f64 = -1;
}

// The whole mix will live in this processor: looped musician stems, the lead
// voice from the score, per-lane hit ticks and one-shots.
export class Engine extends AudioProcessor<Snapshot<EngineState>> {
    state: Snapshot<EngineState>? = null;
    out: EngineState = new EngineState();
    channels: i32 = 2;
    frames: f64 = 0;

    override init(sampleRate: f64, maxFrames: i32, channels: i32, state: Snapshot<EngineState>): void {
        this.state = state;
        this.channels = channels;
        this.out.state = 1;
        this.out.sampleRate = sampleRate;
    }

    override process(out: StaticArray<f32>, frames: i32, startFrame: f64): void {
        let count = frames * this.channels;
        for (let i = 0; i < count; i++) {
            out[i] = 0;
        }
        this.frames += frames;
        this.out.framesRendered = this.frames;
        this.state!.publish(this.out);
    }
}
