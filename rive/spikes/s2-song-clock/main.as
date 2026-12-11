// S2 spike: does an AudioProcessor render music from data, and can the main
// lane read a song clock accurate enough to judge key presses?
// Metronome: 120 BPM click (1 kHz, 20 ms decay), accent every 4th beat,
// two-note bass ostinato alternating per beat; tempo steps to 150 BPM at beat 16.
import { Layout, Context } from "rive/host";
import { KeyboardEvent, PointerEvent } from "rive/events";
import { Audio, AudioHandle, AudioProcessor } from "rive/audio";
import { Snapshot } from "rive/shared";
import { PropertyNumber } from "rive/data";

export class SongState {
    framesRendered: f64 = 0;
    sampleRate: f64 = 0;
    blocks: f64 = 0;
    maxFrames: f64 = 0;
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

export class Clock extends Layout {
    state: Snapshot<SongState> = Snapshot.create<SongState>();
    latest: SongState = new SongState();
    player: AudioHandle? = null;
    songTimeFrame: f64 = 0;
    started: bool = false;

    pA: PropertyNumber? = null;
    pF: PropertyNumber? = null;
    pD: PropertyNumber? = null;
    pFR: PropertyNumber? = null;
    pB: PropertyNumber? = null;
    pMF: PropertyNumber? = null;
    pPresses: PropertyNumber? = null;
    pPA: PropertyNumber? = null;
    pPF: PropertyNumber? = null;
    pPS: PropertyNumber? = null;
    pETF: PropertyNumber? = null;
    pAR: PropertyNumber? = null;
    pSR: PropertyNumber? = null;
    pArm: PropertyNumber? = null;

    override init(context: Context): bool {
        let vm = context.viewModel();
        if (vm != null) {
            this.pA = vm.getNumber("songTimeAudio");
            this.pF = vm.getNumber("songTimeFrame");
            this.pD = vm.getNumber("diffMs");
            this.pFR = vm.getNumber("framesRendered");
            this.pB = vm.getNumber("blocks");
            this.pMF = vm.getNumber("maxFrames");
            this.pPresses = vm.getNumber("presses");
            this.pPA = vm.getNumber("lastPressAudio");
            this.pPF = vm.getNumber("lastPressFrame");
            this.pPS = vm.getNumber("lastPointerStamp");
            this.pETF = vm.getNumber("engineTimeFrame");
            this.pAR = vm.getNumber("audioRate");
            this.pSR = vm.getNumber("sampleRate");
            this.pArm = vm.getNumber("startArm");
        }
        let arm = this.pArm == null || this.pArm.value == 0;
        if (arm) {
            this.start();
        }
        return true;
    }

    start(): void {
        if (this.started) { return; }
        this.started = true;
        this.state.publish(this.latest);
        this.player = Audio.start(() => new Metronome(), this.state);
    }

    songTimeAudio(): f64 {
        let r = this.latest.sampleRate;
        return r > 0 ? this.latest.framesRendered / r : 0;
    }

    override advance(seconds: f64): bool {
        if (!this.started && this.pArm != null && this.pArm.value != 0) {
            this.start();
        }
        this.state.latestInto(this.latest);
        if (this.started) {
            this.songTimeFrame += seconds;
        }
        let a = this.songTimeAudio();
        let f = this.songTimeFrame;
        if (this.pA != null) { this.pA.value = a; }
        if (this.pF != null) { this.pF.value = f; }
        if (this.pD != null) { this.pD.value = (a - f) * 1000; }
        if (this.pFR != null) { this.pFR.value = this.latest.framesRendered; }
        if (this.pB != null) { this.pB.value = this.latest.blocks; }
        if (this.pMF != null) { this.pMF.value = this.latest.maxFrames; }
        if (this.pETF != null) { this.pETF.value = Audio.timeFrame(); }
        if (this.pAR != null) { this.pAR.value = Audio.sampleRate(); }
        if (this.pSR != null) { this.pSR.value = Audio.processorSampleRate(); }
        return true;
    }

    override keyboardEvent(event: KeyboardEvent): bool {
        if (event.phase != "down") { return false; }
        // KeyboardEvent carries no timestamp field; the reads below stamp the
        // moment the handler runs, i.e. the frame boundary the event is
        // delivered on.
        if (this.pPresses != null) { this.pPresses.value = this.pPresses.value + 1; }
        if (this.pPA != null) { this.pPA.value = this.songTimeAudio(); }
        if (this.pPF != null) { this.pPF.value = this.songTimeFrame; }
        return true;
    }

    override pointerDown(event: PointerEvent): void {
        if (this.pPS != null) { this.pPS.value = event.timeStamp; }
        if (this.pPA != null) { this.pPA.value = this.songTimeAudio(); }
        if (this.pPF != null) { this.pPF.value = this.songTimeFrame; }
        event.hit();
    }
}
