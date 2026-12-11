// Flowstate game loop, ported from the validated Luau implementation to
// AnimaScript so the game and the GPU-native Cloudway renderer can live in
// one wasm scripting project. The Luau file remains in the project folder as
// reference only and is excluded from the build.

import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Vector } from "rive/vector";
import { Mat2D } from "rive/mat2d";
import { Path } from "rive/path";
import { Paint, PaintStyle, StrokeCap, BlendMode } from "rive/paint";
import { Color } from "rive/color";
import { Audio, AudioSource, AudioSound } from "rive/audio";
import { PointerEvent, KeyboardEvent, GamepadEvent } from "rive/events";
import { ViewModel, PropertyNumber, PropertyBoolean, PropertyString, PropertyTrigger } from "rive/data";

const FINISH_SCROLL: f64 = 4200;      // ride is complete when scroll reaches this
const STOP_SCROLL: f64 = 4240;        // post-finish coasting never passes this
const GATE_STATIONS: f64[] = [849, 2335, 3609];   // phase boundaries
const BEAT: f64[] = [30.0 / 60.0, 25.0 / 60.0, 20.0 / 60.0, 28.0 / 60.0]; // seconds between strokes: warmup, night climb, breakthrough, crest
const WISP_FIRST: f64 = 240;
const WISP_STEP: f64 = 220;
const WISP_COUNT: i32 = 18;

const GRADE_START: i32 = 0;
const GRADE_PERFECT: i32 = 1;
const GRADE_GOOD: i32 = 2;
const GRADE_EARLY: i32 = 3;
const GRADE_LATE: i32 = 4;
const GRADE_SLIP: i32 = 5;
const GRADE_RESUME: i32 = 6;

const DIAL_X: f64 = 446;
const DIAL_Y: f64 = 332;
function clamp(v: f64, lo: f64, hi: f64): f64 {
    return Math.max(lo, Math.min(hi, v));
}

function clamp01(v: f64): f64 {
    return clamp(v, 0, 1);
}

function disc(path: Path, cx: f64, cy: f64, r: f64): void {
    let n = 24;
    for (let i = 0; i <= n; i++) {
        let a = (Math.PI * 2 * <f64>i) / <f64>n;
        let x = cx + Math.cos(a) * r;
        let y = cy + Math.sin(a) * r;
        if (i == 0) {
            path.moveTo(Vector.xy(<f32>x, <f32>y));
        } else {
            path.lineTo(Vector.xy(<f32>x, <f32>y));
        }
    }
    path.close();
}

function arc(path: Path, cx: f64, cy: f64, r: f64, a0: f64, a1: f64): void {
    let n = <i32>Math.max(4, Math.ceil(Math.abs(a1 - a0) * 14));
    for (let i = 0; i <= n; i++) {
        let a = a0 + (a1 - a0) * <f64>i / <f64>n;
        let x = cx + Math.cos(a) * r;
        let y = cy + Math.sin(a) * r;
        if (i == 0) {
            path.moveTo(Vector.xy(<f32>x, <f32>y));
        } else {
            path.lineTo(Vector.xy(<f32>x, <f32>y));
        }
    }
}

function angleOf(x: f64, y: f64, cx: f64, cy: f64): f64 {
    return Math.atan2(y - cy, x - cx);
}

function wrappedDelta(a: f64, b: f64): f64 {
    let d = a - b;
    while (d > Math.PI) {
        d -= Math.PI * 2;
    }
    while (d < -Math.PI) {
        d += Math.PI * 2;
    }
    return d;
}

function fillPaint(color: Color): Paint {
    let p = new Paint();
    p.style = PaintStyle.fill;
    p.color = color;
    return p;
}

function strokePaint(color: Color, thickness: f32): Paint {
    let p = new Paint();
    p.style = PaintStyle.stroke;
    p.color = color;
    p.thickness = thickness;
    p.cap = StrokeCap.round;
    return p;
}

function mmss(t: f64): string {
    let m = <i32>Math.floor(t / 60);
    let s10 = <i32>Math.floor((t - <f64>m * 60) * 10 + 0.5);
    if (s10 >= 600) {
        m += 1;
        s10 = 0;
    }
    let whole = s10 / 10;
    let tenth = s10 % 10;
    let s = m.toString() + ":";
    if (whole < 10) {
        s += "0";
    }
    return s + whole.toString() + "." + tenth.toString();
}

export class Main extends Layout {
    @input scrollSpeed: f64 = 85;

    size: Vector = Vector.xy(640, 400);
    vm: ViewModel? = null;
    rider: ViewModel? = null;
    riderIsRiding: PropertyBoolean? = null;
    riderCadence: PropertyNumber? = null;
    riderEffort: PropertyNumber? = null;
    riderSprint: PropertyBoolean? = null;
    riderRecovery: PropertyBoolean? = null;
    riderReady: PropertyBoolean? = null;
    riderTired: PropertyBoolean? = null;
    riderScarf: PropertyNumber? = null;
    riderReward: PropertyTrigger? = null;
    riderFinish: PropertyTrigger? = null;
    cadenceOut: PropertyNumber? = null;
    effortOut: PropertyNumber? = null;
    flowOut: PropertyNumber? = null;
    fatigueOut: PropertyNumber? = null;
    scoreOut: PropertyNumber? = null;
    scrollOut: PropertyNumber? = null;
    lowOut: PropertyNumber? = null;
    highOut: PropertyNumber? = null;
    phaseOut: PropertyString? = null;
    statusOut: PropertyString? = null;
    scoreLineOut: PropertyString? = null;
    startedOut: PropertyBoolean? = null;
    finishedOut: PropertyBoolean? = null;
    flowSecondsOut: PropertyNumber? = null;
    rideTimeOut: PropertyNumber? = null;
    crankAngleOut: PropertyNumber? = null;
    playfieldXOut: PropertyNumber? = null;
    playfieldYOut: PropertyNumber? = null;
    playfieldScaleOut: PropertyNumber? = null;
    nextWispOut: PropertyNumber? = null;
    wispHitsOut: PropertyNumber? = null;
    wispStreakOut: PropertyNumber? = null;
    phaseIndexOut: PropertyNumber? = null;
    dawnOut: PropertyNumber? = null;
    nextGateOut: PropertyNumber? = null;
    gateClearsOut: PropertyNumber? = null;
    medalTierOut: PropertyNumber? = null;
    streakOut: PropertyNumber? = null;
    strokeCountOut: PropertyNumber? = null;
    strokeGradeOut: PropertyNumber? = null;
    beatIntervalOut: PropertyNumber? = null;
    autopilotIn: PropertyNumber? = null;

    clock: f64 = 0;
    rideStartClock: f64 = 0;
    rideTime: f64 = 0;
    power: f64 = 0;
    flow: f64 = 0;
    effort: f64 = 0;
    scroll: f64 = 0;
    flowSeconds: f64 = 0;
    dawn: f64 = 0;
    streak: i32 = 0;
    bestStreak: i32 = 0;
    strokeCount: i32 = 0;
    judged: i32 = 0;
    clean: i32 = 0;
    lastSide: i32 = -1;
    lastStrokeAt: f64 = 0;
    lastPressAt: f64 = -10;
    lastGrade: i32 = -1;
    strokeGrade: i32 = 0;
    graceStrokes: i32 = 0;
    coasting: bool = false;
    started: bool = false;
    finished: bool = false;
    finishAt: f64 = 0;
    crankShown: f64 = Math.PI * 1.5;
    padLeftDown: bool = false;
    padRightDown: bool = false;
    dragging: bool = false;
    dragAccum: f64 = 0;
    lastAngle: f64 = 0;
    feedbackT: f64 = 0;
    feedbackGrade: i32 = -1;
    rewardStep: i32 = 0;
    nextWisp: i32 = 0;
    wispHits: i32 = 0;
    wispStreak: i32 = 0;
    wispMessageT: f64 = 0;
    lastWispHit: bool = false;
    nextGate: i32 = 0;
    gateClears: i32 = 0;
    gateMessageT: f64 = 0;
    lastGateClear: bool = false;
    gateQuicker: bool = false;
    finishPulseDone: bool = false;
    warnCooldown: f64 = 0;
    sceneScale: f64 = 1;
    sceneX: f64 = 0;
    sceneY: f64 = 0;
    viewW: f64 = 640;
    viewH: f64 = 400;
    focalScale: f64 = 1;
    dialCX: f64 = 446;
    dialCY: f64 = 332;
    dialScale: f64 = 1;
    riderAX: f64 = 338;
    riderAY: f64 = 210;
    riderScale: f64 = 1;
    burstT: f64 = 0;
    gateFlash: f64 = 0;
    gateFlashGood: bool = false;
    lastPhaseIndex: i32 = 0;

    windSource: AudioSource? = null;
    dawnSource: AudioSource? = null;
    tickSource: AudioSource? = null;
    chimeSource: AudioSource? = null;
    warningSource: AudioSource? = null;
    shimmerSource: AudioSource? = null;
    windSound: AudioSound? = null;
    shimmerSound: AudioSound? = null;

    panelPaint: Paint = fillPaint(Color.rgba(8, 21, 43, 115));
    ringPaint: Paint = strokePaint(Color.rgba(155, 232, 219, 89), 2);
    flowPaint: Paint = strokePaint(Color.rgba(255, 208, 96, 230), 3);
    zoneGoodPaint: Paint = strokePaint(Color.rgba(255, 201, 105, 56), 6);
    zonePerfectPaint: Paint = strokePaint(Color.rgba(255, 214, 120, 243), 6);
    crankPaint: Paint = strokePaint(Color.rgba(232, 242, 248, 217), 3);
    pedalPaint: Paint = fillPaint(Color.rgba(155, 232, 219, 255));
    feedbackPaint: Paint = strokePaint(Color.rgba(255, 208, 96, 0), 3);
    burstPaint: Paint = strokePaint(Color.rgba(255, 226, 138, 0), 2);
    gateFlashPaint: Paint = strokePaint(Color.rgba(255, 214, 110, 0), 3.2);
    panelPath: Path = new Path();
    flowPath: Path = new Path();
    ringPath: Path = new Path();
    zonePath: Path = new Path();
    crankPath: Path = new Path();
    pedalsPath: Path = new Path();
    feedbackPath: Path = new Path();
    burstPath: Path = new Path();
    gateFlashPath: Path = new Path();

    override init(context: Context): bool {
        this.windSource = context.audio("wind");
        this.dawnSource = context.audio("dawn");
        this.tickSource = context.audio("tick");
        this.chimeSource = context.audio("chime");
        this.warningSource = context.audio("warning");
        this.shimmerSource = context.audio("shimmer");
        let vm = context.viewModel();
        if (vm != null) {
            this.vm = vm;
            this.cadenceOut = vm.getNumber("cadence");
            this.effortOut = vm.getNumber("effort");
            this.flowOut = vm.getNumber("flow");
            this.fatigueOut = vm.getNumber("fatigue");
            this.scoreOut = vm.getNumber("score");
            this.scrollOut = vm.getNumber("scroll");
            this.lowOut = vm.getNumber("targetLow");
            this.highOut = vm.getNumber("targetHigh");
            this.phaseOut = vm.getString("phaseLabel");
            this.statusOut = vm.getString("statusLine");
            this.scoreLineOut = vm.getString("scoreLine");
            this.startedOut = vm.getBoolean("started");
            this.finishedOut = vm.getBoolean("finished");
            this.flowSecondsOut = vm.getNumber("flowSeconds");
            this.rideTimeOut = vm.getNumber("rideTime");
            this.crankAngleOut = vm.getNumber("crankAngle");
            this.playfieldXOut = vm.getNumber("playfieldX");
            this.playfieldYOut = vm.getNumber("playfieldY");
            this.playfieldScaleOut = vm.getNumber("playfieldScale");
            this.nextWispOut = vm.getNumber("nextWisp");
            this.wispHitsOut = vm.getNumber("wispHits");
            this.wispStreakOut = vm.getNumber("wispStreak");
            this.phaseIndexOut = vm.getNumber("phaseIndex");
            this.dawnOut = vm.getNumber("dawn");
            this.nextGateOut = vm.getNumber("nextGate");
            this.gateClearsOut = vm.getNumber("gateClears");
            this.medalTierOut = vm.getNumber("medalTier");
            this.streakOut = vm.getNumber("streak");
            this.strokeCountOut = vm.getNumber("strokeCount");
            this.strokeGradeOut = vm.getNumber("strokeGrade");
            this.beatIntervalOut = vm.getNumber("beatInterval");
            this.autopilotIn = vm.getNumber("autopilot");
            let riderProp = vm.getViewModel("rider");
            if (riderProp != null) {
                this.rider = riderProp!.value;
                this.riderIsRiding = this.rider!.getBoolean("isRiding");
                this.riderCadence = this.rider!.getNumber("cadence");
                this.riderEffort = this.rider!.getNumber("effort");
                this.riderSprint = this.rider!.getBoolean("isSprint");
                this.riderRecovery = this.rider!.getBoolean("isRecovery");
                this.riderReady = this.rider!.getBoolean("isReady");
                this.riderTired = this.rider!.getBoolean("isFatigued");
                this.riderScarf = this.rider!.getNumber("scarfWave");
                this.riderReward = this.rider!.getTrigger("rewardPulse");
                this.riderFinish = this.rider!.getTrigger("finishPulse");
            }
        }
        this.flowPaint.blendMode = BlendMode.additive;
        this.feedbackPaint.blendMode = BlendMode.additive;
        this.burstPaint.blendMode = BlendMode.screen;
        this.gateFlashPaint.blendMode = BlendMode.additive;
        this.gateFlashPaint.feather = 2;
        return true;
    }

    override resize(width: f64, height: f64, scale: f64): void {
        this.size = Vector.xy(<f32>width, <f32>height);
        let w = width > 0 ? width : 640;
        let h = height > 0 ? height : 400;
        this.viewW = w;
        this.viewH = h;
        // Same focalScale curve the 3D world uses; the HUD rider anchor is
        // derived from the camera constants so rings land on the cyclist.
        let aspect = h > 0 ? w / h : 1.6;
        this.focalScale = aspect >= 1 ? 1.0 : 0.72 + 0.28 * clamp01((aspect - 0.45) / 0.55);
        let portrait = w < h;
        let fit = Math.max(0.05, Math.min(w / 640, h / 400));
        if (portrait) {
            this.sceneScale = w / 400;
            this.sceneX = 0;
            this.sceneY = 0.05 * h;
            this.dialCX = w / 2;
            this.dialCY = 0.86 * h;
            this.dialScale = w / 300;
        } else {
            this.sceneScale = fit;
            this.sceneX = 0;
            this.sceneY = (h - 400 * fit) * 0.5;
            this.dialCX = w / 2 + 126 * fit;
            this.dialCY = this.sceneY + DIAL_Y * fit;
            this.dialScale = fit;
        }
        this.riderAX = w / 2 + 0.045 * h * this.focalScale;
        this.riderAY = h / 2 * (1.10 - 0.05 * this.focalScale);
        this.riderScale = h / 400 * this.focalScale;
    }

    phaseIndex(): i32 {
        return this.nextGate < 3 ? this.nextGate : 3;
    }

    resetRide(): void {
        this.rideTime = 0;
        this.power = 0;
        this.flow = 0;
        this.effort = 0;
        this.scroll = 0;
        this.flowSeconds = 0;
        this.dawn = 0;
        this.streak = 0;
        this.bestStreak = 0;
        this.strokeCount = 0;
        this.judged = 0;
        this.clean = 0;
        this.lastSide = -1;
        this.lastStrokeAt = 0;
        this.lastGrade = -1;
        this.strokeGrade = 0;
        this.graceStrokes = 3;
        this.coasting = false;
        this.started = false;
        this.finished = false;
        this.rewardStep = 0;
        this.nextWisp = 0;
        this.wispHits = 0;
        this.wispStreak = 0;
        this.wispMessageT = 0;
        this.nextGate = 0;
        this.gateClears = 0;
        this.gateMessageT = 0;
        this.lastGateClear = false;
        this.finishPulseDone = false;
        this.warnCooldown = 0;
        this.feedbackT = 0;
        this.feedbackGrade = -1;
        this.burstT = 0;
        this.gateFlash = 0;
        this.gateFlashGood = false;
        this.lastPhaseIndex = 0;
    }

    playOnce(source: AudioSource?, volume: f32): void {
        if (source == null) {
            return;
        }
        let sound = Audio.play(source);
        if (sound != null) {
            sound.volume = volume;
        }
    }

    stroke(side: i32, t: f64): void {
        let sincePress = t - this.lastPressAt;
        this.lastPressAt = t;
        if (this.finished) {
            // The medal card survives mashing: a restart needs a real pause
            // both after the finish and after the rider's last press.
            if (this.clock - this.finishAt >= 3.0 && sincePress >= 0.7) {
                this.resetRide();
            } else {
                return;
            }
        }
        let T = BEAT[this.phaseIndex()];
        let grade = GRADE_START;
        if (!this.started) {
            this.started = true;
            this.rideStartClock = t;
            grade = GRADE_START;
        } else {
            let dt = t - this.lastStrokeAt;
            if (side == this.lastSide) {
                grade = GRADE_SLIP;
            } else if (dt > 1.75 * T) {
                grade = GRADE_RESUME;
            } else {
                let e = (dt - T) / T;
                let goodWin = this.graceStrokes > 0 ? 0.45 : 0.30;
                if (Math.abs(e) <= 0.14) {
                    grade = GRADE_PERFECT;
                } else if (Math.abs(e) <= goodWin) {
                    grade = GRADE_GOOD;
                } else if (e < 0) {
                    grade = GRADE_EARLY;
                } else {
                    grade = GRADE_LATE;
                }
            }
        }
        this.strokeCount += 1;
        if (this.graceStrokes > 0) {
            this.graceStrokes -= 1;
        }
        if (grade == GRADE_PERFECT) {
            this.power += 0.34;
            this.flow += 0.045;
            this.streak += 1;
            this.judged += 1;
            this.clean += 1;
            this.playOnce(this.tickSource, 0.22);
        } else if (grade == GRADE_GOOD) {
            this.power += 0.26;
            this.flow += 0.018;
            this.streak += 1;
            this.judged += 1;
            this.clean += 1;
            this.playOnce(this.tickSource, 0.13);
        } else if (grade == GRADE_EARLY) {
            this.power += 0.05;
            this.flow -= 0.10;
            this.streak = 0;
            this.judged += 1;
            if (this.warnCooldown <= 0) {
                this.playOnce(this.warningSource, 0.08);
                this.warnCooldown = 0.4;
            }
        } else if (grade == GRADE_LATE) {
            this.power += 0.16;
            this.flow -= 0.08;
            this.streak = 0;
            this.judged += 1;
            this.playOnce(this.tickSource, 0.08);
        } else if (grade == GRADE_SLIP) {
            this.power += 0.03;
            this.flow -= 0.05;
            this.streak = 0;
            this.judged += 1;
        } else {
            // START and RESUME: a free stroke back onto the beat.
            this.power += 0.26;
            this.streak = 1;
            this.playOnce(this.tickSource, 0.13);
        }
        if (this.streak > this.bestStreak) {
            this.bestStreak = this.streak;
        }
        if (this.streak == 4) {
            this.playOnce(this.chimeSource, 0.30);
        } else if (this.streak > 4 && (this.streak - 4) % 16 == 0) {
            this.playOnce(this.chimeSource, 0.20);
        }
        this.strokeGrade = grade == GRADE_PERFECT ? 2 : (grade == GRADE_GOOD || grade == GRADE_START || grade == GRADE_RESUME ? 1 : 0);
        this.lastGrade = grade;
        this.lastSide = side;
        this.lastStrokeAt = t;
        if (grade == GRADE_PERFECT || grade == GRADE_GOOD || grade == GRADE_EARLY || grade == GRADE_LATE || grade == GRADE_SLIP) {
            this.feedbackT = 0.25;
            this.feedbackGrade = grade;
        }
    }

    override keyboardEvent(event: KeyboardEvent): bool {
        if (event.phase != "down") {
            return false;
        }
        let key = event.key;
        let isLeft = key == 65 || key == 97 || key == 263;
        let isRight = key == 68 || key == 100 || key == 262;
        if (isLeft || isRight) {
            this.stroke(isLeft ? 0 : 1, this.clock);
            return true;
        }
        return false;
    }

    override gamepadEvent(event: GamepadEvent): bool {
        let leftDown = event.buttonPressed(6) || event.buttonPressed(14) || event.buttonValue(6) > 0.45;
        let rightDown = event.buttonPressed(7) || event.buttonPressed(15) || event.buttonValue(7) > 0.45;
        if (event.buttonPressed(0) && this.finished) {
            this.stroke(0, this.clock);
        }
        if (leftDown && !this.padLeftDown) {
            this.stroke(0, this.clock);
        }
        if (rightDown && !this.padRightDown) {
            this.stroke(1, this.clock);
        }
        this.padLeftDown = leftDown;
        this.padRightDown = rightDown;
        return leftDown || rightDown;
    }

    override pointerDown(event: PointerEvent): void {
        event.hit();
        this.dragging = true;
        this.dragAccum = 0;
        let p = event.position;
        this.lastAngle = angleOf(p.x, p.y, this.dialCX, this.dialCY);
        this.stroke(p.x < this.viewW / 2 ? 0 : 1, this.clock);
    }

    override pointerMove(event: PointerEvent): void {
        if (!this.dragging) {
            return;
        }
        event.hit();
        let p = event.position;
        let a = angleOf(p.x, p.y, this.dialCX, this.dialCY);
        let d = wrappedDelta(a, this.lastAngle);
        this.lastAngle = a;
        if (d > 0) {
            this.dragAccum += d;
            while (this.dragAccum >= Math.PI) {
                this.dragAccum -= Math.PI;
                this.stroke(this.strokeCount % 2, this.clock);
            }
        }
    }

    override pointerUp(event: PointerEvent): void {
        event.hit();
        this.dragging = false;
    }

    writeRider(effort: f64): void {
        if (this.rider == null) {
            return;
        }
        let cadence = this.started && !this.coasting ? 30.0 / BEAT[this.phaseIndex()] : 0;
        if (this.riderIsRiding != null) this.riderIsRiding!.value = this.started && !this.coasting && !this.finished;
        if (this.riderCadence != null) this.riderCadence!.value = cadence;
        if (this.riderEffort != null) this.riderEffort!.value = effort;
        if (this.riderSprint != null) this.riderSprint!.value = this.streak >= 4;
        if (this.riderRecovery != null) this.riderRecovery!.value = this.started && this.coasting;
        if (this.riderReady != null) this.riderReady!.value = !this.started;
        if (this.riderTired != null) this.riderTired!.value = this.coasting;
        if (this.riderScarf != null) {
            this.riderScarf!.value = Math.sin(this.rideTime * 5.4 + this.crankShown * 0.22) * (0.045 + effort * 0.105) - 0.025;
        }
        let step = <i32>Math.floor(this.flow * 4);
        if (step > this.rewardStep) {
            this.rewardStep = step;
            if (this.riderReward != null) {
                this.riderReward!.fire();
            }
        }
        if (this.finished && !this.finishPulseDone) {
            this.finishPulseDone = true;
            if (this.riderFinish != null) {
                this.riderFinish!.fire();
            }
        }
    }

    override advance(seconds: f64): bool {
        if (this.vm == null) {
            return true;
        }
        let dt = Math.min(seconds, 0.25);
        this.clock += dt;

        let autopilot = 0.0;
        if (this.autopilotIn != null) {
            autopilot = this.autopilotIn.value;
        }
        if (autopilot != 0 && !this.finished) {
            let k = autopilot < 1.5 ? 1.0 : (autopilot < 2.5 ? 1.22 : 0.5);
            if (!this.started) {
                this.stroke(0, this.clock);
            }
            for (let guard = 0; guard < 64 && !this.finished; guard++) {
                let nt = this.lastStrokeAt + k * BEAT[this.phaseIndex()];
                if (nt > this.clock) {
                    break;
                }
                this.stroke(this.strokeCount % 2, nt);
            }
        }

        let phase = this.phaseIndex();
        let T = BEAT[phase];
        this.power = Math.min(this.power * Math.exp(-0.37 * dt / T), 1.15);
        this.coasting = this.started && !this.finished && (this.clock - this.lastStrokeAt) > 1.75 * T;
        if (this.coasting) {
            this.flow -= 0.22 * dt;
            this.streak = 0;
        }
        this.flow = clamp01(this.flow);
        let inFlow = this.streak >= 4;

        let effortTarget = this.finished ? 0 : clamp01(this.power * (0.60 + 0.40 * this.flow));
        this.effort += (effortTarget - this.effort) * (1 - Math.exp(-6 * dt));
        if (this.started) {
            this.scroll += this.effort * dt * this.scrollSpeed;
            if (this.finished && this.scroll > STOP_SCROLL) {
                this.scroll = STOP_SCROLL;
            }
            if (!this.finished) {
                this.rideTime = this.clock - this.rideStartClock;
            }
        }
        if (inFlow && !this.finished) {
            this.flowSeconds += dt;
        }
        this.dawn = clamp01(Math.pow(this.flowSeconds / 42, 1.2));

        // The travelling pedal sweeps bottom to top in exactly one beat and
        // waits there; the press should land as it arrives.
        let phi = this.started ? Math.min((this.clock - this.lastStrokeAt) / T, 1) : 1;
        let crankTarget = Math.PI / 2 + (<f64>this.strokeCount + phi) * Math.PI;
        let crankDelta = crankTarget - this.crankShown;
        if (crankDelta > 0) {
            this.crankShown += crankDelta * (1 - Math.exp(-20 * dt));
        }

        while (this.started && !this.finished && this.nextWisp < WISP_COUNT && this.scroll >= WISP_FIRST + <f64>this.nextWisp * WISP_STEP) {
            if (inFlow) {
                this.wispHits += 1;
                this.wispStreak += 1;
                this.flow = clamp01(this.flow + 0.05);
                this.burstT = 0.58;
                this.lastWispHit = true;
                this.playOnce(this.chimeSource, 0.30);
            } else {
                this.wispStreak = 0;
                this.lastWispHit = false;
            }
            this.wispMessageT = 1.2;
            this.nextWisp += 1;
        }

        while (this.started && !this.finished && this.nextGate < GATE_STATIONS.length && this.scroll >= GATE_STATIONS[this.nextGate]) {
            let newT = BEAT[this.nextGate + 1];
            this.gateQuicker = newT < T;
            if (inFlow) {
                this.gateClears += 1;
                this.flow = clamp01(this.flow + 0.10);
                this.lastGateClear = true;
                this.gateFlash = 0.55;
                this.gateFlashGood = true;
                this.playOnce(this.dawnSource, 0.30);
            } else {
                this.lastGateClear = false;
                this.gateFlash = 0.55;
                this.gateFlashGood = false;
            }
            this.gateMessageT = 2.5;
            this.nextGate += 1;
            this.graceStrokes = 3;
            phase = this.phaseIndex();
            T = BEAT[phase];
        }

        if (this.started && !this.finished && this.scroll >= FINISH_SCROLL) {
            this.finished = true;
            this.finishAt = this.clock;
        }

        this.burstT = Math.max(0, this.burstT - dt);
        this.gateFlash = Math.max(0, this.gateFlash - dt);
        this.wispMessageT = Math.max(0, this.wispMessageT - dt);
        this.gateMessageT = Math.max(0, this.gateMessageT - dt);
        this.feedbackT = Math.max(0, this.feedbackT - dt);
        this.warnCooldown = Math.max(0, this.warnCooldown - dt);

        if (this.started && !this.finished && this.windSource != null) {
            if (this.windSound == null || this.windSound!.completed()) {
                this.windSound = Audio.play(this.windSource);
            }
            if (this.windSound != null) {
                this.windSound!.volume = <f32>clamp(0.10 + this.effort * 0.34 + this.flow * 0.15, 0.04, 0.55);
            }
        } else if (this.windSound != null) {
            this.windSound!.volume = <f32>clamp(this.windSound!.volume - dt * 0.5, 0, 1);
        }

        if (this.started && !this.finished && this.shimmerSource != null) {
            if (this.flow > 0.04) {
                if (this.shimmerSound == null || this.shimmerSound!.completed()) {
                    this.shimmerSound = Audio.play(this.shimmerSource);
                }
                if (this.shimmerSound != null) {
                    this.shimmerSound!.volume = <f32>clamp(this.flow * 0.16 + clamp01(this.flowSeconds / 50) * 0.07, 0, 0.24);
                }
            } else if (this.shimmerSound != null) {
                this.shimmerSound!.volume = <f32>clamp(this.shimmerSound!.volume - dt * 0.35, 0, 1);
            }
        } else if (this.shimmerSound != null) {
            this.shimmerSound!.volume = <f32>clamp(this.shimmerSound!.volume - dt * 0.5, 0, 1);
        }

        let cadence = this.started && !this.coasting ? 30.0 / T : 0;
        let cleanPct = this.judged > 0 ? <f64>this.clean / <f64>this.judged : 0;
        let medalTier = this.rideTime <= 62 && cleanPct >= 0.90 ? 3 : (this.rideTime <= 75 ? 2 : (this.rideTime <= 95 ? 1 : 0));

        if (this.cadenceOut != null) this.cadenceOut!.value = cadence;
        if (this.effortOut != null) this.effortOut!.value = this.effort;
        if (this.flowOut != null) this.flowOut!.value = this.flow;
        if (this.fatigueOut != null) this.fatigueOut!.value = 0;
        if (this.scoreOut != null) this.scoreOut!.value = 0;
        if (this.scrollOut != null) this.scrollOut!.value = this.scroll;
        if (this.lowOut != null) this.lowOut!.value = 0;
        if (this.highOut != null) this.highOut!.value = 1;
        if (this.phaseOut != null) {
            if (this.finished) {
                this.phaseOut!.value = "";
            } else {
                let label = "warmup";
                if (phase == 1) {
                    label = "night climb";
                } else if (phase == 2) {
                    label = "breakthrough";
                } else if (phase == 3) {
                    label = "crest";
                }
                this.phaseOut!.value = label + "  ·  " + mmss(this.rideTime);
            }
        }
        if (this.statusOut != null) {
            let status = "find the rhythm";
            if (!this.started) {
                status = "push as each pedal reaches the top";
            } else if (this.finished) {
                status = "";
            } else if (this.gateMessageT > 0 && this.gateQuicker) {
                status = "gate — quicker now";
            } else if (this.gateMessageT > 0) {
                status = "gate — ease the tempo";
            } else if (this.wispMessageT > 0 && this.lastWispHit) {
                status = "wisp caught";
            } else if (this.wispMessageT > 0) {
                status = "wisp missed — hold the rhythm";
            } else if (this.coasting) {
                status = "keep pedalling";
            } else if (this.streak >= 4) {
                status = "in flow  ·  " + this.streak.toString();
            } else if (this.lastGrade == GRADE_EARLY) {
                status = "too soon — wait for the top";
            } else if (this.lastGrade == GRADE_LATE) {
                status = "too late — push sooner";
            }
            this.statusOut!.value = status;
        }
        if (this.scoreLineOut != null) {
            this.scoreLineOut!.value = mmss(this.rideTime) + "  ·  " + (<i32>Math.floor(cleanPct * 100 + 0.5)).toString() + "% clean  ·  " + this.wispHits.toString() + "/" + WISP_COUNT.toString() + " wisps";
        }
        if (this.startedOut != null) this.startedOut!.value = this.started;
        if (this.finishedOut != null) this.finishedOut!.value = this.finished;
        if (this.flowSecondsOut != null) this.flowSecondsOut!.value = this.flowSeconds;
        if (this.rideTimeOut != null) this.rideTimeOut!.value = this.rideTime;
        if (this.crankAngleOut != null) this.crankAngleOut!.value = this.crankShown;
        if (this.playfieldXOut != null) this.playfieldXOut!.value = this.sceneX;
        if (this.playfieldYOut != null) this.playfieldYOut!.value = this.sceneY;
        if (this.playfieldScaleOut != null) this.playfieldScaleOut!.value = this.sceneScale;
        if (this.nextWispOut != null) this.nextWispOut!.value = this.nextWisp;
        if (this.wispHitsOut != null) this.wispHitsOut!.value = this.wispHits;
        if (this.wispStreakOut != null) this.wispStreakOut!.value = this.wispStreak;
        if (this.nextGateOut != null) this.nextGateOut!.value = this.nextGate;
        if (this.gateClearsOut != null) this.gateClearsOut!.value = this.gateClears;
        if (this.medalTierOut != null) this.medalTierOut!.value = medalTier;
        if (this.streakOut != null) this.streakOut!.value = this.streak;
        if (this.strokeCountOut != null) this.strokeCountOut!.value = this.strokeCount;
        if (this.strokeGradeOut != null) this.strokeGradeOut!.value = this.strokeGrade;
        if (this.beatIntervalOut != null) this.beatIntervalOut!.value = T;
        if (this.phaseIndexOut != null) this.phaseIndexOut!.value = phase;
        if (this.dawnOut != null) this.dawnOut!.value = this.dawn;
        this.lastPhaseIndex = phase;
        this.writeRider(this.effort);
        return true;
    }

    override draw(renderer: Renderer): void {
        renderer.save();
        // Dial space: the pedal dial's 640x400 design coords mapped through
        // its per-orientation centre and scale.
        renderer.transform(Mat2D.values(<f32>this.dialScale, 0, 0, <f32>this.dialScale, <f32>(this.dialCX - DIAL_X * this.dialScale), <f32>(this.dialCY - DIAL_Y * this.dialScale)));

        // Stroke feedback: a brief eased pulse for clean strokes, a decaying
        // horizontal shake and red zone tint for mistimed ones.
        let fbU = 1 - this.feedbackT / 0.25;
        let fbEase = 1 - (1 - fbU) * (1 - fbU);
        let shake = 0.0;
        let badFlash = false;
        if (this.feedbackT > 0 && (this.feedbackGrade == GRADE_EARLY || this.feedbackGrade == GRADE_LATE || this.feedbackGrade == GRADE_SLIP)) {
            shake = Math.sin(fbU * 12.0) * 3.0 * (1 - fbU);
            badFlash = this.feedbackT > 0.07;
        }
        let cx = DIAL_X + shake;
        let cy = DIAL_Y;
        let dialAlpha = this.finished ? 0.3 : 1.0;

        this.panelPath.reset();
        disc(this.panelPath, cx, cy, 38);
        this.panelPaint.color = Color.rgba(8, 21, 43, <i32>(115 * dialAlpha));
        renderer.drawPath(this.panelPath, this.panelPaint);

        let flow = this.flowOut != null ? this.flowOut!.value : 0;
        if (flow > 0.01) {
            this.flowPath.reset();
            arc(this.flowPath, cx, cy, 38, -Math.PI / 2, -Math.PI / 2 + flow * Math.PI * 2);
            this.flowPaint.color = Color.rgba(255, 208, 96, <i32>(230 * dialAlpha));
            renderer.drawPath(this.flowPath, this.flowPaint);
        }

        this.ringPath.reset();
        disc(this.ringPath, cx, cy, 28);
        this.ringPaint.color = Color.rgba(155, 232, 219, <i32>(89 * dialAlpha));
        renderer.drawPath(this.ringPath, this.ringPaint);

        // The strike zone sits at 12 o'clock: the outer arc is the good
        // window, the hot inner arc is perfect.
        let top = -Math.PI / 2;
        let goodA = badFlash ? Color.rgba(255, 90, 110, <i32>(120 * dialAlpha)) : Color.rgba(255, 201, 105, <i32>(56 * dialAlpha));
        let perfectA = badFlash ? Color.rgba(255, 90, 110, <i32>(200 * dialAlpha)) : (this.feedbackT > 0 && this.feedbackGrade == GRADE_PERFECT ? Color.rgba(255, 255, 255, <i32>(245 * dialAlpha)) : Color.rgba(255, 214, 120, <i32>(243 * dialAlpha)));
        this.zonePath.reset();
        arc(this.zonePath, cx, cy, 28, top - 0.30 * Math.PI, top + 0.30 * Math.PI);
        this.zoneGoodPaint.color = goodA;
        renderer.drawPath(this.zonePath, this.zoneGoodPaint);
        this.zonePath.reset();
        arc(this.zonePath, cx, cy, 28, top - 0.14 * Math.PI, top + 0.14 * Math.PI);
        this.zonePerfectPaint.color = perfectA;
        renderer.drawPath(this.zonePath, this.zonePerfectPaint);

        this.crankPath.reset();
        let a0 = this.crankShown;
        let a1 = this.crankShown + Math.PI;
        this.crankPath.moveTo(Vector.xy(<f32>(cx + Math.cos(a0) * 28), <f32>(cy + Math.sin(a0) * 28)));
        this.crankPath.lineTo(Vector.xy(<f32>cx, <f32>cy));
        this.crankPath.lineTo(Vector.xy(<f32>(cx + Math.cos(a1) * 28), <f32>(cy + Math.sin(a1) * 28)));
        this.crankPaint.color = Color.rgba(232, 242, 248, <i32>(217 * dialAlpha));
        renderer.drawPath(this.crankPath, this.crankPaint);

        // Pedal side s sits at crankShown + s*pi. The next expected side is
        // the one travelling toward (or waiting in) the strike zone.
        let nextSide = this.started ? this.strokeCount % 2 : 0;
        this.pedalsPath.reset();
        for (let s = 0; s < 2; s++) {
            let pa = this.crankShown + <f64>s * Math.PI;
            let r = 5.5;
            if (!this.started && s == 0) {
                r = 5.5 + (Math.sin(this.clock * 1.2 * Math.PI * 2) * 0.5 + 0.5) * 1.5;
            }
            disc(this.pedalsPath, cx + Math.cos(pa) * 28, cy + Math.sin(pa) * 28, r);
            let alpha = s == nextSide ? 255 : 115;
            this.pedalPaint.color = s == 0
                ? Color.rgba(155, 232, 219, <i32>(alpha * dialAlpha))
                : Color.rgba(255, 140, 120, <i32>(alpha * dialAlpha));
            renderer.drawPath(this.pedalsPath, this.pedalPaint);
            this.pedalsPath.reset();
        }

        if (this.feedbackT > 0 && (this.feedbackGrade == GRADE_PERFECT || this.feedbackGrade == GRADE_GOOD)) {
            let r0 = this.feedbackGrade == GRADE_PERFECT ? 30 + 16 * fbEase : 30 + 10 * fbEase;
            let alpha = <i32>((this.feedbackGrade == GRADE_PERFECT ? 220 : 180) * (1 - fbU) * dialAlpha);
            this.feedbackPaint.color = this.feedbackGrade == GRADE_PERFECT
                ? Color.rgba(255, 208, 96, alpha)
                : Color.rgba(155, 232, 219, alpha);
            this.feedbackPath.reset();
            disc(this.feedbackPath, cx, cy, r0);
            renderer.drawPath(this.feedbackPath, this.feedbackPaint);
        }

        renderer.restore();

        // Rider space: wisp rings and the gate flash anchor to the projected
        // cyclist position, scaled with the world lens.
        renderer.save();
        renderer.transform(Mat2D.values(<f32>this.riderScale, 0, 0, <f32>this.riderScale, <f32>this.riderAX, <f32>this.riderAY));
        if (this.gateFlash > 0) {
            let u = clamp01(1 - this.gateFlash / 0.55);
            let alpha = <i32>(170 * (1 - u));
            this.gateFlashPaint.color = this.gateFlashGood ? Color.rgba(255, 214, 110, alpha) : Color.rgba(255, 82, 72, alpha);
            this.gateFlashPath.reset();
            disc(this.gateFlashPath, 0, 0, 40 + u * 26);
            renderer.drawPath(this.gateFlashPath, this.gateFlashPaint);
        }

        // Wisp burst: two additive gold rings easing out over 0.5 s, the
        // second trailing by 0.08 s.
        if (this.burstT > 0) {
            let t = 0.58 - this.burstT;
            if (t < 0.5) {
                let u = t / 0.5;
                this.burstPaint.color = Color.rgba(255, 226, 138, <i32>(160 * (1 - u)));
                this.burstPaint.thickness = <f32>(3 - 2 * u);
                this.burstPath.reset();
                disc(this.burstPath, 0, 0, 10 + 42 * u);
                renderer.drawPath(this.burstPath, this.burstPaint);
            }
            if (t > 0.08) {
                let u2 = Math.min((t - 0.08) / 0.5, 1.0);
                this.burstPaint.color = Color.rgba(255, 226, 138, <i32>(160 * (1 - u2)));
                this.burstPaint.thickness = <f32>(3 - 2 * u2);
                this.burstPath.reset();
                disc(this.burstPath, 0, 0, 6 + 28 * u2);
                renderer.drawPath(this.burstPath, this.burstPaint);
            }
        }
        renderer.restore();
    }
}
