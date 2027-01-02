// S2 spike: does an AudioProcessor render music from data, and can the main
// lane read a song clock accurate enough to judge key presses?
// Metronome: 120 BPM click (1 kHz, 20 ms decay), accent every 4th beat,
// two-note bass ostinato alternating per beat; tempo steps to 150 BPM at beat 16.
import { Layout, Context } from "rive/host";
import { KeyboardEvent, PointerEvent } from "rive/events";
import { Audio, AudioHandle } from "rive/audio";
import { Snapshot } from "rive/shared";
import { PropertyNumber, PropertyString } from "rive/data";
import { Renderer } from "rive/renderer";
import { Vector } from "rive/vector";
import { Path } from "rive/path";
import { Paint, PaintStyle } from "rive/paint";
import { Color } from "rive/color";

import { SongState, Metronome } from "./metronome";
export { Metronome } from "./metronome";

export class Clock extends Layout {
    state: Snapshot<SongState> = Snapshot.create<SongState>();
    latest: SongState = new SongState();
    player: AudioHandle? = null;
    songTimeFrame: f64 = 0;
    started: bool = false;
    w: f64 = 0;
    h: f64 = 0;

    ringPath: Path = new Path();
    framePath: Path = new Path();
    dotPath: Path = new Path();
    basePaint: Paint = new Paint();
    audioPaint: Paint = new Paint();
    framePaint: Paint = new Paint();
    dotPaint: Paint = new Paint();
    dotDimPaint: Paint = new Paint();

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

    sFrames: PropertyString? = null;
    sTime: PropertyString? = null;
    sDiff: PropertyString? = null;
    sPrompt: PropertyString? = null;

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
            this.sFrames = vm.getString("lineFrames");
            this.sTime = vm.getString("lineTime");
            this.sDiff = vm.getString("lineDiff");
            this.sPrompt = vm.getString("prompt");
        }
        this.basePaint.style = PaintStyle.stroke;
        this.audioPaint.style = PaintStyle.stroke;
        this.framePaint.style = PaintStyle.stroke;
        this.dotDimPaint.style = PaintStyle.stroke;
        // No VM (should not happen in this scene) means nothing can arm the
        // start on a later advance; start now, as before.
        if (this.pArm == null) {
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

    override resize(width: f64, height: f64, scale: f64): void {
        this.w = width;
        this.h = height;
    }

    // Closed-form beat start for the frame clock: beats 0-14 every 0.5 s,
    // beats >= 15 every 0.4 s. Returns the song time of the last beat at t.
    frameBeatStart(t: f64, index: StaticArray<f64>): f64 {
        if (t < 7.5) {
            index[0] = Math.floor(t / 0.5);
            return index[0] * 0.5;
        }
        index[0] = 15 + Math.floor((t - 7.5) / 0.4);
        return 7.5 + (index[0] - 15) * 0.4;
    }

    circle(path: Path, cx: f64, cy: f64, r: f64): void {
        let k = r * 0.5523;
        path.reset();
        path.moveTo(Vector.xy(<f32>(cx + r), <f32>cy));
        path.cubicTo(Vector.xy(<f32>(cx + r), <f32>(cy + k)), Vector.xy(<f32>(cx + k), <f32>(cy + r)), Vector.xy(<f32>cx, <f32>(cy + r)));
        path.cubicTo(Vector.xy(<f32>(cx - k), <f32>(cy + r)), Vector.xy(<f32>(cx - r), <f32>(cy + k)), Vector.xy(<f32>(cx - r), <f32>cy));
        path.cubicTo(Vector.xy(<f32>(cx - r), <f32>(cy - k)), Vector.xy(<f32>(cx - k), <f32>(cy - r)), Vector.xy(<f32>cx, <f32>(cy - r)));
        path.cubicTo(Vector.xy(<f32>(cx + k), <f32>(cy - r)), Vector.xy(<f32>(cx + r), <f32>(cy - k)), Vector.xy(<f32>(cx + r), <f32>cy));
        path.close();
    }

    override draw(renderer: Renderer): void {
        if (this.w <= 0 || this.h <= 0) { return; }
        let cx = this.w / 2;
        let cy = this.h * 0.42;
        let base = Math.min(this.w, this.h);
        let r1 = base * 0.30;
        let r2 = r1 * 0.72;

        // Faint base rings so the shape reads before/after flashes.
        this.basePaint.color = Color.rgba(120, 150, 190, 60);
        this.basePaint.thickness = <f32>(base * 0.012);
        this.circle(this.ringPath, cx, cy, r1);
        renderer.drawPath(this.ringPath, this.basePaint);
        this.circle(this.framePath, cx, cy, r2);
        renderer.drawPath(this.framePath, this.basePaint);

        if (this.started) {
            // Outer ring: audio clock flash, accent beat in a second colour.
            let rate = this.latest.sampleRate;
            if (rate > 0 && this.latest.lastBeatFrame >= 0) {
                let age = (this.latest.framesRendered - this.latest.lastBeatFrame) / rate;
                let alpha = Math.max(0, 1 - age / 0.15);
                if (alpha > 0) {
                    let bi = <i64>this.latest.beatIndex;
                    if (bi % 4 == 0) {
                        this.audioPaint.color = Color.rgba(255, 120, 220, <u8>(alpha * 255));
                    } else {
                        this.audioPaint.color = Color.rgba(80, 220, 255, <u8>(alpha * 255));
                    }
                    this.audioPaint.thickness = <f32>(base * 0.022);
                    renderer.drawPath(this.ringPath, this.audioPaint);
                }
            }
            // Inner ring: frame clock flash.
            let idx = new StaticArray<f64>(1);
            let bs = this.frameBeatStart(this.songTimeFrame, idx);
            let ageF = this.songTimeFrame - bs;
            let alphaF = Math.max(0, 1 - ageF / 0.15);
            if (alphaF > 0) {
                this.framePaint.color = Color.rgba(255, 200, 90, <u8>(alphaF * 255));
                this.framePaint.thickness = <f32>(base * 0.018);
                renderer.drawPath(this.framePath, this.framePaint);
            }
        }

        // Row of 4 dots: beat within the bar (audio clock).
        let spacing = base * 0.09;
        let dr = base * 0.024;
        this.dotDimPaint.color = Color.rgba(140, 160, 190, 140);
        this.dotDimPaint.thickness = <f32>(base * 0.006);
        let lit = this.started && this.latest.lastBeatFrame >= 0
            ? <i32>((<i64>this.latest.beatIndex) % 4) : -1;
        for (let d = 0; d < 4; d++) {
            this.circle(this.dotPath, cx + (d - 1.5) * spacing, cy, dr);
            if (d == lit) {
                if (lit == 0) {
                    this.dotPaint.color = Color.rgb(255, 120, 220);
                } else {
                    this.dotPaint.color = Color.rgb(80, 220, 255);
                }
                renderer.drawPath(this.dotPath, this.dotPaint);
            } else {
                renderer.drawPath(this.dotPath, this.dotDimPaint);
            }
        }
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
        if (this.sFrames != null) {
            this.sFrames.value = "audio frames: " + (<i64>this.latest.framesRendered).toString();
        }
        if (this.sTime != null) {
            this.sTime.value = "song time: " + (Math.round(a * 100) / 100).toString()
                + "  bpm: " + (<i64>this.latest.bpm).toString();
        }
        if (this.sDiff != null) {
            this.sDiff.value = "clock diff: " + (Math.round((a - f) * 10000) / 10).toString() + " ms";
        }
        if (this.sPrompt != null) {
            this.sPrompt.value = this.started ? "" : "tap to start sound";
        }
        return true;
    }

    override keyboardEvent(event: KeyboardEvent): bool {
        if (event.phase != "down") { return false; }
        this.start();
        // KeyboardEvent carries no timestamp field; the reads below stamp the
        // moment the handler runs, i.e. the frame boundary the event is
        // delivered on.
        if (this.pPresses != null) { this.pPresses.value = this.pPresses.value + 1; }
        if (this.pPA != null) { this.pPA.value = this.songTimeAudio(); }
        if (this.pPF != null) { this.pPF.value = this.songTimeFrame; }
        return true;
    }

    override pointerDown(event: PointerEvent): void {
        this.start();
        if (this.pPS != null) { this.pPS.value = event.timeStamp; }
        if (this.pPA != null) { this.pPA.value = this.songTimeAudio(); }
        if (this.pPF != null) { this.pPF.value = this.songTimeFrame; }
        event.hit();
    }
}
