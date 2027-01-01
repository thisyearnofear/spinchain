// The screens (contract 3.4): title, levels, how-to, calibrate, ride HUD,
// pause, results. Text is shaped and drawn here so the screens need no bound
// text nodes; everything reads the Core-owned view model and never writes it.
// Hit rectangles for every button go into ui/buttons.as for Core to test.

import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Paint, PaintStyle, StrokeCap, Gradient, GradientStop } from "rive/paint";
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Vector } from "rive/vector";
import { Path } from "rive/path";
import { PropertyNumber, PropertyBoolean, PropertyString, PropertyEnum } from "rive/data";
import { Font, Text, TextRunStyle } from "rive/text";

import { board } from "../core/notes";
import {
    buttons,
    titleButtonY, titleButtonWidth, routeCardsY,
    BTN_CRUISE, BTN_RHYTHM, BTN_VIRTUOSO, BTN_HOWTO, BTN_SYNC,
    BTN_SKIP, BTN_MINUS, BTN_PLUS, BTN_DONE,
    BTN_PAUSE, BTN_RESUME, BTN_RESTART, BTN_QUIT, BTN_AGAIN, BTN_LEVELS,
    BTN_ROUTE1, BTN_ROUTE2, BTN_ROUTE3, BTN_ROUTE4, BTN_ROUTE5, BTN_DAILY, BTN_ENCORE,
    BTN_WAKE,
} from "./buttons";

const CORNER: f64 = 0.5523;

function clamp01(v: f64): f64 {
    return Math.max(0, Math.min(1, v));
}

function point(x: f64, y: f64): Vector {
    return Vector.xy(<f32>x, <f32>y);
}

function roundRect(path: Path, x: f64, y: f64, w: f64, h: f64, r: f64): void {
    let radius = Math.min(r, Math.min(w, h) * 0.5);
    let k = radius * CORNER;
    let x1 = x + radius;
    let x2 = x + w - radius;
    let y1 = y + radius;
    let y2 = y + h - radius;
    path.moveTo(point(x1, y));
    path.lineTo(point(x2, y));
    path.cubicTo(point(x2 + k, y), point(x + w, y1 - k), point(x + w, y1));
    path.lineTo(point(x + w, y2));
    path.cubicTo(point(x + w, y2 + k), point(x2 + k, y + h), point(x2, y + h));
    path.lineTo(point(x1, y + h));
    path.cubicTo(point(x1 - k, y + h), point(x, y2 + k), point(x, y2));
    path.lineTo(point(x, y1));
    path.cubicTo(point(x, y1 - k), point(x1 - k, y), point(x1, y));
    path.close();
}

function ellipse(path: Path, cx: f64, cy: f64, rx: f64, ry: f64): void {
    let kx = rx * CORNER;
    let ky = ry * CORNER;
    path.moveTo(point(cx + rx, cy));
    path.cubicTo(point(cx + rx, cy + ky), point(cx + kx, cy + ry), point(cx, cy + ry));
    path.cubicTo(point(cx - kx, cy + ry), point(cx - rx, cy + ky), point(cx - rx, cy));
    path.cubicTo(point(cx - rx, cy - ky), point(cx - kx, cy - ry), point(cx, cy - ry));
    path.cubicTo(point(cx + kx, cy - ry), point(cx + rx, cy - ky), point(cx + rx, cy));
    path.close();
}

export class Hud extends Layout {
    ctx: Context? = null;
    width: f64 = 390;
    height: f64 = 844;
    ready: bool = false;

    pScore: PropertyNumber? = null;
    pStreak: PropertyNumber? = null;
    pMult: PropertyNumber? = null;
    pAcc: PropertyNumber? = null;
    pStarted: PropertyBoolean? = null;
    pFinished: PropertyBoolean? = null;
    pSeconds: PropertyNumber? = null;
    pCountIn: PropertyNumber? = null;
    pClockState: PropertyNumber? = null;
    pBeat: PropertyNumber? = null;
    pBar: PropertyNumber? = null;
    pLevel: PropertyNumber? = null;
    pGroove: PropertyNumber? = null;
    pTiming: PropertyString? = null;
    pHitSeq: PropertyNumber? = null;
    pSprinting: PropertyBoolean? = null;
    pSprintCharge: PropertyNumber? = null;
    pFirstLightReady: PropertyNumber? = null;
    pFirstLightActive: PropertyNumber? = null;
    pFirstLightLeft: PropertyNumber? = null;
    pWorldWoken: PropertyNumber? = null;
    pDawnGrade: PropertyNumber? = null;
    pDawn: PropertyNumber? = null;
    pDuskRelapse: PropertyNumber? = null;
    pCleanPhrases: PropertyNumber? = null;
    pMusiciansAwake: PropertyNumber? = null;
    pWaveSeq: PropertyNumber? = null;
    pWavePower: PropertyNumber? = null;
    pWakeSeq: PropertyNumber? = null;
    pWakeWho: PropertyNumber? = null;
    pResult: PropertyString? = null;
    pScreen: PropertyEnum? = null;
    pScreenPrev: PropertyEnum? = null;
    pFadeT: PropertyNumber? = null;
    pMedals: PropertyNumber? = null;
    pBestCruise: PropertyNumber? = null;
    pBestRhythm: PropertyNumber? = null;
    pBestVirtuoso: PropertyNumber? = null;
    pCalibPhase: PropertyNumber? = null;
    pClicksLeft: PropertyNumber? = null;
    pHowtoLeft: PropertyNumber? = null;
    pResultsT: PropertyNumber? = null;
    pChorusTotal: PropertyNumber? = null;
    pProgress: PropertyNumber? = null;
    pOffset: PropertyNumber? = null;
    pRouteId: PropertyNumber? = null;
    pDailyOn: PropertyNumber? = null;
    pEncoreLoop: PropertyNumber? = null;
    pGhostBest: PropertyNumber? = null;
    pGhostDelta: PropertyNumber? = null;
    pHintMode: PropertyNumber? = null;
    pUnlocked2: PropertyNumber? = null;
    pUnlocked3: PropertyNumber? = null;
    pUnlocked4: PropertyNumber? = null;
    pUnlocked5: PropertyNumber? = null;
    pRoutesInfo: PropertyString? = null;
    pAwake: StaticArray<PropertyNumber?> = new StaticArray<PropertyNumber?>(6);

    font: Font? = null;
    pale: Paint = new Paint();
    halo: Paint = new Paint();
    dim: Paint = new Paint();
    faint: Paint = new Paint();
    accent: Paint = new Paint();
    panel: Paint = new Paint();
    btnFill: Paint = new Paint();
    btnEdge: Paint = new Paint();
    focusEdge: Paint = new Paint();
    cool: Paint = new Paint();
    warm: Paint = new Paint();
    medalPaint: Paint = new Paint();
    // Glass thumb harps: a stroke paint recoloured per lane (lane colours
    // match the board's note faces), the label paint, a shared brass face
    // gradient and one glass gradient per lane slot, plus face/ink.
    touchLabelPaint: Paint = new Paint();
    padFace: Paint = new Paint();
    padRim: Paint = new Paint();
    inkPaint: Paint = new Paint();
    brass: Paint = new Paint();
    glass: Array<Paint> = [new Paint(), new Paint(), new Paint(), new Paint()];
    glassReady: bool = false;
    harpPath: Path = new Path();
    harpRed: Array<i32> = [120, 140, 255, 255];
    harpGreen: Array<i32> = [196, 232, 198, 148];
    harpBlue: Array<i32> = [240, 205, 120, 128];

    title: Text = new Text();
    eyebrow: Text = new Text();
    sub: Text = new Text();
    getReady: Text = new Text();
    countHint: Text = new Text();
    lastCountHint: string = "";
    score: Text = new Text();
    streak: Text = new Text();
    acc: Text = new Text();
    mult: Text = new Text();
    timing: Text = new Text();
    hintLine: Text = new Text();
    chorusCap: Text = new Text();
    done: Text = new Text();
    doneScore: Text = new Text();
    doneAcc: Text = new Text();
    doneLine: Text = new Text();
    songName: Text = new Text();
    songInfo: Text = new Text();
    howtoA: Text = new Text();
    howtoB: Text = new Text();
    howtoC: Text = new Text();
    howtoLeft: Text = new Text();
    calibTitle: Text = new Text();
    calibSub: Text = new Text();
    calibValue: Text = new Text();
    calibHint: Text = new Text();
    pausedLabel: Text = new Text();
    pausedSub: Text = new Text();
    lastPaused: string = "";
    lastPausedSub: string = "";
    medalLabels: Array<Text> = [new Text(), new Text(), new Text()];
    caps: Array<Text> = [new Text(), new Text(), new Text()];
    // Pad labels: one per lane, reshaped when the modality changes.
    touchLabels: Array<Text> = [new Text(), new Text(), new Text(), new Text()];
    lastPadLabels: StaticArray<string> = new StaticArray<string>(4);
    practiceHead: Text = new Text();
    practiceSub: Text = new Text();
    lastPracticeHead: string = "";
    lastPracticeSub: string = "";
    padShape: Path = new Path();
    padRing: Path = new Path();
    routeCaps: Array<Text> = [];
    routeDetails: Array<Text> = [];
    lastSongName: string = "";
    lastSongInfo: string = "";
    resultsSub: Text = new Text();

    // One shaped label per button id, re-shaped through set() whenever the
    // label text actually changes (ids are shared between screens).
    btnLabels: StaticArray<Text> = new StaticArray<Text>(64);
    lastButtonLabels: StaticArray<string> = new StaticArray<string>(64);
    lastDetails: Array<string> = [];

    titleStyle: TextRunStyle? = null;
    eyebrowStyle: TextRunStyle? = null;
    subStyle: TextRunStyle? = null;
    readyStyle: TextRunStyle? = null;
    scoreStyle: TextRunStyle? = null;
    smallStyle: TextRunStyle? = null;
    accStyle: TextRunStyle? = null;
    multStyle: TextRunStyle? = null;
    timingStyle: TextRunStyle? = null;
    doneStyle: TextRunStyle? = null;
    doneScoreStyle: TextRunStyle? = null;
    doneAccStyle: TextRunStyle? = null;
    practiceStyle: TextRunStyle? = null;
    practiceSubStyle: TextRunStyle? = null;
    lineStyle: TextRunStyle? = null;
    btnStyle: TextRunStyle? = null;
    capStyle: TextRunStyle? = null;
    sprintStyle: TextRunStyle? = null;
    portraitStyle: TextRunStyle? = null;
    bigValueStyle: TextRunStyle? = null;
    cardStyle: TextRunStyle? = null;
    touchStyle: TextRunStyle? = null;

    lastScore: string = "";
    lastStreak: string = "";
    lastAcc: string = "";
    lastMult: string = "";
    lastTiming: string = "";
    sprintLabel: Text = new Text();
    lastSprintLabel: string = "";
    wakeToast: Text = new Text();
    lastWakeToast: string = "";
    worldWokenLabel: Text = new Text();
    lastWorldWoken: string = "";
    dawnCaption: Text = new Text();
    encore: Text = new Text();
    lastEncore: string = "";
    ghostBest: Text = new Text();
    ghostDelta: Text = new Text();
    lastGhostBest: string = "";
    lastGhostDelta: string = "";
    lastDoneScore: string = "";
    lastDoneAcc: string = "";
    lastResult: string = "";
    lastHowto: string = "";
    lastCalib: string = "";
    lastHint: string = "";
    lastDone: string = "";

    rect: Path = new Path();
    dotShape: Path = new Path();
    tickLit: Path = new Path();
    tickDim: Path = new Path();
    scrimShape: Path = new Path();
    medalShape: Path = new Path();
    progressShape: Path = new Path();
    pauseShape: Path = new Path();

    override init(context: Context): bool {
        this.ctx = context;
        let vm = context.viewModel();
        if (vm != null) {
            this.pScore = vm.getNumber("score");
            this.pStreak = vm.getNumber("streak");
            this.pMult = vm.getNumber("multiplier");
            this.pAcc = vm.getNumber("accuracy");
            this.pStarted = vm.getBoolean("started");
            this.pFinished = vm.getBoolean("finished");
            this.pSeconds = vm.getNumber("songSeconds");
            this.pCountIn = vm.getNumber("countInSeconds");
            this.pClockState = vm.getNumber("clockState");
            this.pBeat = vm.getNumber("beatPhase");
            this.pBar = vm.getNumber("bar");
            this.pLevel = vm.getNumber("level");
            this.pGroove = vm.getNumber("groove");
            this.pTiming = vm.getString("timing");
            this.pHitSeq = vm.getNumber("hitSeq");
            this.pSprinting = vm.getBoolean("sprinting");
            this.pSprintCharge = vm.getNumber("sprintCharge");
            this.pFirstLightReady = vm.getNumber("firstLightReady");
            this.pFirstLightActive = vm.getNumber("firstLightActive");
            this.pFirstLightLeft = vm.getNumber("firstLightLeft");
            this.pWorldWoken = vm.getNumber("worldWoken");
            this.pDawnGrade = vm.getNumber("dawnGrade");
            this.pDawn = vm.getNumber("dawn");
            this.pDuskRelapse = vm.getNumber("duskRelapse");
            this.pCleanPhrases = vm.getNumber("cleanPhrases");
            this.pMusiciansAwake = vm.getNumber("musiciansAwake");
            this.pWaveSeq = vm.getNumber("waveSeq");
            this.pWavePower = vm.getNumber("wavePower");
            this.pWakeSeq = vm.getNumber("wakeSeq");
            this.pWakeWho = vm.getNumber("wakeWho");
            this.pResult = vm.getString("resultLine");
            this.pScreen = vm.getEnum("screen");
            this.pScreenPrev = vm.getEnum("screenPrev");
            this.pFadeT = vm.getNumber("fadeT");
            this.pMedals = vm.getNumber("medals");
            this.pBestCruise = vm.getNumber("bestCruise");
            this.pBestRhythm = vm.getNumber("bestRhythm");
            this.pBestVirtuoso = vm.getNumber("bestVirtuoso");
            this.pCalibPhase = vm.getNumber("calibPhase");
            this.pClicksLeft = vm.getNumber("clicksLeft");
            this.pHowtoLeft = vm.getNumber("howtoLeft");
            this.pResultsT = vm.getNumber("resultsT");
            this.pChorusTotal = vm.getNumber("chorusTotal");
            this.pCover = vm.getNumber("coverShot");
            this.pProgress = vm.getNumber("progress");
            this.pOffset = vm.getNumber("audioOffsetMs");
            this.pRouteId = vm.getNumber("routeId");
            this.pDailyOn = vm.getNumber("dailyOn");
            this.pEncoreLoop = vm.getNumber("encoreLoop");
            this.pGhostBest = vm.getNumber("ghostBest");
            this.pGhostDelta = vm.getNumber("ghostDelta");
            this.pHintMode = vm.getNumber("hintMode");
            this.pUnlocked2 = vm.getNumber("unlocked2");
            this.pUnlocked3 = vm.getNumber("unlocked3");
            this.pUnlocked4 = vm.getNumber("unlocked4");
            this.pUnlocked5 = vm.getNumber("unlocked5");
            this.pRoutesInfo = vm.getString("routesInfo");
            let awakeNames = ["awake0", "awake1", "awake2", "awake3", "awake4", "awake5"];
            for (let i = 0; i < 6; i++) {
                this.pAwake[i] = vm.getNumber(awakeNames[i]);
            }
        }

        this.pale.style = PaintStyle.fill;
        this.dim.style = PaintStyle.fill;
        this.faint.style = PaintStyle.fill;
        this.accent.style = PaintStyle.fill;
        this.panel.style = PaintStyle.fill;
        this.btnFill.style = PaintStyle.fill;
        this.btnEdge.style = PaintStyle.stroke;
        this.btnEdge.thickness = 1.2;
        this.focusEdge.style = PaintStyle.stroke;
        this.focusEdge.thickness = 2;
        this.cool.style = PaintStyle.fill;
        this.warm.style = PaintStyle.fill;
        this.medalPaint.style = PaintStyle.fill;
        this.touchLabelPaint.style = PaintStyle.fill;
        this.padFace.style = PaintStyle.fill;
        this.padRim.style = PaintStyle.stroke;
        this.padRim.cap = StrokeCap.butt;
        this.inkPaint.style = PaintStyle.fill;
        for (let i = 0; i < 4; i++) {
            this.lastPadLabels[i] = "";
        }

        let font = context.font("Inter");
        if (font == null) {
            context.log("ui: Inter font missing");
            return false;
        }
        this.font = font;

        this.titleStyle = this.style(40, this.pale, 5);
        this.eyebrowStyle = this.style(12, this.dim, 4.2);
        this.subStyle = this.style(15, this.dim, 0.4);
        this.readyStyle = this.style(17, this.accent, 3);
        this.scoreStyle = this.style(30, this.pale, 0.5);
        this.smallStyle = this.style(12, this.dim, 0.6);
        this.accStyle = this.style(22, this.pale, 0.3);
        this.multStyle = this.style(13, this.accent, 0.4);
        this.timingStyle = this.style(13, this.accent, 1.4);
        this.doneStyle = this.style(26, this.pale, 4);
        this.doneScoreStyle = this.style(52, this.accent, 0.5);
        this.doneAccStyle = this.style(17, this.pale, 0.3);
        this.lineStyle = this.style(12, this.faint, 0.2);
        this.btnStyle = this.style(15, this.pale, 0.6);
        this.capStyle = this.style(11, this.faint, 0.4);
        this.sprintStyle = this.style(11, this.accent, 0.8);
        this.portraitStyle = this.style(11, this.accent, 0.5);
        this.bigValueStyle = this.style(30, this.accent, 0.5);
        this.cardStyle = this.style(11, this.pale, 0.8);
        this.touchStyle = this.style(17, this.touchLabelPaint, 1);
        this.practiceStyle = this.style(23, this.pale, 1.2);
        this.practiceSubStyle = this.style(14, this.dim, 0.6);

        for (let i = 0; i < 64; i++) {
            this.btnLabels[i] = new Text();
            this.lastButtonLabels[i] = "";
        }
        for (let i = 0; i < 5; i++) {
            this.routeCaps.push(new Text());
            this.routeDetails.push(new Text());
            this.lastDetails.push("");
        }

        context.log("dawnchorus ui ready");
        return true;
    }

    style(size: f64, paint: Paint, tracking: f64): TextRunStyle {
        let s = new TextRunStyle(this.font!);
        s.size = <f32>size;
        s.paint = paint;
        s.letterSpacing = <f32>tracking;
        return s;
    }

    pCover: PropertyNumber? = null;
    frameSeconds: f64 = 0.016;

    // Motion state (interactive motion design pass): a hit pops the score, the
    // timing word springs in and fades, a sprint entry fires a ring burst and a
    // pulsing SPRINT badge, and the title prompt breathes.
    clock: f64 = 0;
    lastHitSeq: i32 = -1;
    scorePop: f64 = 1;
    timingAge: f64 = 1;
    lastTimingText: string = "";
    sprintingSeen: bool = false;
    sprintAge: f64 = 99;
    lastWaveSeq: i32 = -1;
    wavePulseAge: f64 = 99;
    lastWakeSeqSeen: i32 = -1;
    wakeToastAge: f64 = 99;
    wakeToastWho: i32 = -1;
    duskSmooth: f64 = 0;

    override advance(seconds: f64): bool {
        this.frameSeconds = seconds;
        this.clock += seconds;
        this.scorePop += seconds;
        this.timingAge += seconds;
        this.sprintAge += seconds;
        this.wavePulseAge += seconds;
        this.wakeToastAge += seconds;
        let duskTarget = this.pDuskRelapse != null ? clamp01(this.pDuskRelapse!.value) : 0;
        this.duskSmooth += (duskTarget - this.duskSmooth) * Math.min(1, seconds * 6);
        return true;
    }

    // drawAt with a scale about the anchor (used for hit pops and the timing
    // word spring).
    drawAtScale(renderer: Renderer, label: Text, x: f64, y: f64, centered: bool, scale: f64): void {
        if (label.isEmpty) {
            return;
        }
        let bounds = label.bounds();
        let w = bounds.v1.x - bounds.v0.x;
        let ox = (centered ? x - w * 0.5 * scale : x) - bounds.v0.x;
        renderer.save();
        renderer.transform(Mat2D.withTranslation(<f32>(ox), <f32>(y - bounds.v0.y)));
        if (scale != 1) {
            renderer.transform(Mat2D.withScale(<f32>scale, <f32>scale));
        }
        label.draw(renderer);
        renderer.restore();
    }

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
        this.ready = true;
    }

    set(label: Text, value: string, last: string, style: TextRunStyle): string {
        if (value != last) {
            label.clear();
            label.append(value, style);
        }
        return value;
    }

    drawAt(renderer: Renderer, label: Text, x: f64, y: f64, centered: bool): void {
        if (label.isEmpty) {
            return;
        }
        let bounds = label.bounds();
        let w = bounds.v1.x - bounds.v0.x;
        let ox = (centered ? x - w * 0.5 : x) - bounds.v0.x;
        renderer.save();
        renderer.transform(Mat2D.withTranslation(<f32>ox, <f32>(y - bounds.v0.y)));
        label.draw(renderer);
        renderer.restore();
    }

    drawRight(renderer: Renderer, label: Text, right: f64, y: f64): void {
        if (label.isEmpty) {
            return;
        }
        let bounds = label.bounds();
        this.drawAt(renderer, label, right - (bounds.v1.x - bounds.v0.x), y, false);
    }

    paintAlpha(paint: Paint, r: i32, g: i32, b: i32, a: i32, alpha: f64): void {
        paint.color = Color.rgba(r, g, b, <i32>(<f64>a * alpha));
    }

    screenName(index: i32): string {
        let names = ["title", "routes", "howto", "calibrate", "ride", "pause", "results", "none"];
        return index >= 0 && index < names.length ? names[index] : "title";
    }

    screenIndex(name: string): i32 {
        if (name == "routes") {
            return 1;
        }
        if (name == "howto") {
            return 2;
        }
        if (name == "calibrate") {
            return 3;
        }
        if (name == "ride") {
            return 4;
        }
        if (name == "pause") {
            return 5;
        }
        if (name == "results") {
            return 6;
        }
        return 0;
    }

    override draw(renderer: Renderer): void {
        if (!this.ready || this.font == null) {
            return;
        }
        let screen = this.pScreen != null ? this.pScreen!.value : "title";
        let prev = this.pScreenPrev != null ? this.pScreenPrev!.value : "none";
        let fade = this.pFadeT != null ? this.pFadeT!.value : 1;
        // Buttons belong to the arriving screen only.
        buttons().clear();
        // The title -> ride handoff never crossfades: practice prompts
        // must not be half-covered by stale title buttons.
        if (prev != "none" && fade < 1 && !(prev == "title" && screen == "ride")) {
            this.drawScreen(renderer, this.screenIndex(prev), 1 - fade * 0.5, false);
        }
        let ease = 1 - (1 - fade) * (1 - fade); // ease-out
        this.drawScreen(renderer, this.screenIndex(screen), ease, true);
    }

    drawScreen(renderer: Renderer, screen: i32, alpha: f64, live: bool): void {
        if (screen == 0) {
            this.drawTitle(renderer, alpha, live);
        } else if (screen == 1) {
            this.drawLevels(renderer, alpha, live);
        } else if (screen == 2) {
            this.drawHowto(renderer, alpha, live);
        } else if (screen == 3) {
            this.drawCalibrate(renderer, alpha, live);
        } else if (screen == 4) {
            this.drawRide(renderer, alpha, live);
        } else if (screen == 5) {
            this.drawRide(renderer, alpha * 0.4, false);
            this.drawPause(renderer, alpha, live);
        } else if (screen == 6) {
            this.drawResults(renderer, alpha, live);
        }
    }

    // A button: register the hit rect, draw it, ring the focused entry.
    drawButton(renderer: Renderer, id: i32, x: f64, y: f64, w: f64, h: f64,
        label: string, enabled: bool, alpha: f64, live: bool, labelFrac: f64 = 0.5): void {
        if (live) {
            buttons().push(id, x, y, w, h, enabled);
        }
        this.rect.reset();
        roundRect(this.rect, x, y, w, h, Math.min(12, h * 0.3));
        // The title's primary CTA fills apricot instead of glass so the one
        // press that starts a ride reads as the main action.
        if (id == BTN_WAKE) {
            this.btnFill.color = Color.rgba(255, 205, 134, <i32>(250 * alpha));
        } else {
            this.btnFill.color = enabled
                ? Color.rgba(30, 22, 52, <i32>(200 * alpha))
                : Color.rgba(18, 15, 32, <i32>(160 * alpha));
        }
        renderer.drawPath(this.rect, this.btnFill);
        this.btnEdge.color = Color.rgba(255, 217, 160, <i32>((enabled ? 90 : 30) * alpha));
        renderer.drawPath(this.rect, this.btnEdge);

        let focused = false;
        if (live && enabled) {
            let list = buttons();
            focused = list.focus == list.count - 1;
        }
        if (focused) {
            this.rect.reset();
            roundRect(this.rect, x - 3, y - 3, w + 6, h + 6, Math.min(14, h * 0.3 + 3));
            this.focusEdge.color = Color.rgba(255, 205, 130, <i32>(200 * alpha));
            renderer.drawPath(this.rect, this.focusEdge);
        }

        if (id >= 0 && id < 64) {
            this.lastButtonLabels[id] = this.set(this.btnLabels[id], label, this.lastButtonLabels[id], this.btnStyle!);
            this.pale.color = id == BTN_WAKE
                ? Color.rgba(64, 24, 56, <i32>((enabled ? 245 : 120) * alpha))
                : Color.rgba(255, 232, 198, <i32>((enabled ? 235 : 90) * alpha));
            this.drawAt(renderer, this.btnLabels[id], x + w * 0.5, y + h * labelFrac - 9, true);
        }
    }

    drawTitle(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        let cx = w * 0.5;
        // Landscape pulls the whole title block up so it clears the buttons
        // (mirrors the artTitleY publish in core).
        let top = h < 560 ? h * 0.14 : h * 0.125;
        // The wordmark is hand-drawn art now: the Lettering Node in scene.rml
        // (bound to artTitle), so the script no longer sets the title text.
        let cover = this.pCover != null && this.pCover!.value > 0.5;
        if (!cover) {
            // SpinChain eyebrow above the hand-drawn wordmark: the game is a
            // SpinChain experiment, and the Realm title reads
            // "SpinChain - Dawn Chorus".
            if (this.eyebrow.isEmpty) {
                this.eyebrow.append("SPINCHAIN    /    SOUND ON", this.eyebrowStyle!);
            }
            this.dim.color = Color.rgba(255, 232, 198, <i32>(190 * alpha));
            this.drawAt(renderer, this.eyebrow, cx, h < 560 ? Math.max(3, top - 46) : Math.max(6, top - 60), true);
            if (this.sub.isEmpty) {
                this.sub.append("Tap the beat to play the melody", this.subStyle!);
            }
            let breathe = 0.78 + 0.22 * (0.5 + 0.5 * Math.sin(this.clock * 2.4));
            this.dim.color = Color.rgba(255, 238, 210, <i32>(248 * breathe * alpha));
            // Very short wide frames skip the subtitle — it would sit on
            // the whale behind the wordmark.
            if (h >= 360) {
                this.drawAtScale(renderer, this.sub, cx, top + (h < 560 ? 38 : 54), true, Math.min(1, w / 330));
            }

            // The invitation: one press rides First Light at once, the other
            // keeps the old route picker a step away. Geometry is shared
            // with Core's buttonsFor (ui/buttons.as).
            let bw = titleButtonWidth(w);
            let by = titleButtonY(h);
            this.drawButton(renderer, BTN_WAKE, cx - bw * 0.5, by, bw, 48, "Wake the sky", true, alpha, live);
            this.drawButton(renderer, BTN_LEVELS, cx - bw * 0.5, by + 56, bw, 42, "Choose route", true, alpha, live);
        }
    }

    // The levels screen: route card + three level buttons + howto/sync.
    // routesInfo packs every route as "title|bpm|m:ss;title|bpm|m:ss;...".
    routeInfo(index: i32, part: i32): string {
        let info = this.pRoutesInfo != null ? this.pRoutesInfo!.value : "";
        if (info.length == 0) {
            return index == 0 ? (part == 0 ? "First Light" : part == 1 ? "112" : "1:17") : "";
        }
        let entries = info.split(";");
        if (index < 0 || index >= entries.length) {
            return "";
        }
        let parts = entries[index].split("|");
        return part < parts.length ? parts[part] : "";
    }

    drawLevels(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        let cx = w * 0.5;
        let compactTitle = h < 560;
        let top = compactTitle ? h * 0.055 : h * 0.14;

        let route = this.pRouteId != null ? <i32>this.pRouteId!.value : 1;
        let title = this.routeInfo(route - 1, 0);
        if (title.length == 0) {
            title = "First Light";
        }
        let upper = title.toUpperCase();
        this.lastSongName = this.set(this.songName, upper, this.lastSongName, this.titleStyle!);
        this.pale.color = Color.rgba(255, 232, 198, <i32>(255 * alpha));
        this.drawAtScale(renderer, this.songName, cx, top, true, compactTitle ? 0.70 : 1);
        // Very short viewports get the title alone: the subtitle would sit on
        // the first card row.
        if (!compactTitle || h >= 350) {
            let infoText = "route " + (<i64>route).toString() + " · " + this.routeInfo(route - 1, 2)
                + " · " + this.routeInfo(route - 1, 1) + " bpm";
            this.lastSongInfo = this.set(this.songInfo, infoText, this.lastSongInfo, this.subStyle!);
            this.dim.color = Color.rgba(255, 232, 198, <i32>(158 * alpha));
            this.drawAt(renderer, this.songInfo, cx, top + (compactTitle ? 38 : 52), true);
        }

        let unlock2 = this.pUnlocked2 != null && this.pUnlocked2!.value > 0.5;
        let unlock3 = this.pUnlocked3 != null && this.pUnlocked3!.value > 0.5;
        let unlock4 = this.pUnlocked4 != null && this.pUnlocked4!.value > 0.5;
        let unlock5 = this.pUnlocked5 != null && this.pUnlocked5!.value > 0.5;
        // Compact spacing in landscape; mirrors Core's buttonsFor.
        let compact = h < 560;
        let cardW = Math.min(w * 0.82, 480);
        let left = cx - cardW * 0.5;
        let cardsY = routeCardsY(h);
        let routeH = compact ? 36 : Math.max(40, Math.min(62, h * 0.075));
        let routeGap = compact ? 8 : Math.min(10, cardW * 0.03);
        let routeW = (cardW - routeGap * 2) / 3;

        // The route row: three hand-drawn card frames (the Card1..3 Nodes in
        // scene.rml, bound to artCard1..3) sit behind this screen; the script
        // draws only the text and the hit region, so the art is never covered.
        let routeIds = [BTN_ROUTE1, BTN_ROUTE2, BTN_ROUTE3];
        for (let i = 0; i < 3; i++) {
            let open = i == 0 || (i == 1 && unlock2) || (i == 2 && unlock3);
            let picked = route == i + 1;
            let x = left + <f64>i * (routeW + routeGap);
            if (live) {
                buttons().push(routeIds[i], x, cardsY, routeW, routeH, open);
            }

            let cardTitle = this.routeInfo(i, 0);
            if (this.routeCaps[i].isEmpty && cardTitle.length > 0) {
                this.routeCaps[i].append(cardTitle.toUpperCase(), this.cardStyle!);
            }
            let textAlpha = open ? (picked ? 235 : 150) : 138;
            this.pale.color = Color.rgba(255, 232, 198, <i32>(textAlpha * alpha));
            this.drawAt(renderer, this.routeCaps[i], x + routeW * 0.5, cardsY + routeH * 0.30, true);
            let detail = open
                ? this.routeInfo(i, 1) + " · " + this.routeInfo(i, 2)
                : "finish route " + (<i64>i).toString();
            this.lastDetails[i] = this.set(this.routeDetails[i], detail, this.lastDetails[i], this.capStyle!);
            this.faint.color = Color.rgba(255, 232, 198, <i32>(150 * alpha));
            this.drawAt(renderer, this.routeDetails[i], x + routeW * 0.5, cardsY + routeH * 0.56, true);
        }

        // Routes 4-5: a second row of two script-drawn cards (their art is not
        // hand-drawn yet; the frames match the style).
        let row2Y = cardsY + routeH + routeGap;
        let w2 = (cardW - routeGap) * 0.5;
        let ids2 = [BTN_ROUTE4, BTN_ROUTE5];
        for (let i = 0; i < 2; i++) {
            let idx = i + 3;
            let open = i == 0 ? unlock4 : unlock5;
            let picked = route == idx + 1;
            let x = left + <f64>i * (w2 + routeGap);
            if (live) {
                buttons().push(ids2[i], x, row2Y, w2, routeH, open);
            }
            this.rect.reset();
            roundRect(this.rect, x, row2Y, w2, routeH, Math.min(10, routeH * 0.3));
            if (picked) {
                this.btnFill.color = Color.rgba(64, 44, 88, <i32>(220 * alpha));
            } else {
                this.btnFill.color = open
                    ? Color.rgba(30, 22, 52, <i32>(170 * alpha))
                    : Color.rgba(18, 15, 32, <i32>(140 * alpha));
            }
            renderer.drawPath(this.rect, this.btnFill);
            this.btnEdge.color = picked
                ? Color.rgba(255, 205, 130, <i32>(200 * alpha))
                : Color.rgba(255, 217, 160, <i32>((open ? 60 : 24) * alpha));
            renderer.drawPath(this.rect, this.btnEdge);
            let cardTitle = this.routeInfo(idx, 0);
            if (this.routeCaps[idx].isEmpty && cardTitle.length > 0) {
                this.routeCaps[idx].append(cardTitle.toUpperCase(), this.cardStyle!);
            }
            let textAlpha = open ? (picked ? 235 : 150) : 138;
            this.pale.color = Color.rgba(255, 232, 198, <i32>(textAlpha * alpha));
            this.drawAt(renderer, this.routeCaps[idx], x + w2 * 0.5, row2Y + routeH * 0.30, true);
            let detail = open
                ? this.routeInfo(idx, 1) + " · " + this.routeInfo(idx, 2)
                : "finish route " + (<i64>idx).toString();
            this.lastDetails[idx] = this.set(this.routeDetails[idx], detail, this.lastDetails[idx], this.capStyle!);
            this.faint.color = Color.rgba(255, 232, 198, <i32>(150 * alpha));
            this.drawAt(renderer, this.routeDetails[idx], x + w2 * 0.5, row2Y + routeH * 0.56, true);
        }

        let y = cardsY + routeH * 2 + routeGap + (compact ? 6 : Math.min(14, h * 0.02) * 1.5);
        let rowH = compact ? 36 : Math.max(42, Math.min(64, h * 0.088));
        let gap = compact ? 6 : Math.min(14, h * 0.02);

        let names = ["CRUISE", "RHYTHM", "VIRTUOSO"];
        let asks = ["keep the pulse · left / right", "play the rhythm · left / right", "play the melody · four tap lanes"];
        let ids = [BTN_CRUISE, BTN_RHYTHM, BTN_VIRTUOSO];
        let bestProps = [this.pBestCruise, this.pBestRhythm, this.pBestVirtuoso];
        for (let i = 0; i < 3; i++) {
            // Virtuoso is a real touch mode (four pointer zones), so no row
            // is gated on having seen a keyboard or gamepad.
            let enabled = true;
            this.drawButton(renderer, ids[i], left, y, cardW, rowH, names[i], enabled, alpha, live, 0.32);
            if (this.caps[i].isEmpty) {
                this.caps[i].append(asks[i], this.capStyle!);
            }
            this.faint.color = Color.rgba(255, 232, 198, <i32>(165 * alpha));
            this.drawAt(renderer, this.caps[i], left + 18, y + rowH * 0.62, false);
            // best medals this visit on the right of the button
            let prop = bestProps[i];
            let medals = prop != null ? <i32>prop!.value : 0;
            this.drawMedalRow(renderer, left + cardW - 78, y + rowH * 0.5, medals, alpha);
            y += rowH + gap;
        }

        let sy = Math.min(y + (compact ? 4 : 8), h - (compact ? 48 : 54));
        let third = cardW / 3;
        let rowH2 = compact ? 34 : 40;
        let dailyOn = this.pDailyOn != null && this.pDailyOn!.value > 0.5;
        this.drawButton(renderer, BTN_HOWTO, left, sy, third, rowH2, "how to play", true, alpha, live);
        this.drawButton(renderer, BTN_DAILY, left + third, sy, third, rowH2,
            dailyOn ? "daily · on" : "daily", true, alpha, live);
        this.drawButton(renderer, BTN_SYNC, left + third * 2, sy, cardW - third * 2, rowH2,
            "sync", true, alpha, live);
    }

    drawMedalRow(renderer: Renderer, x: f64, cy: f64, medals: i32, alpha: f64): void {
        this.medalShape.reset();
        for (let i = 0; i < 3; i++) {
            let lit = (medals & (1 << i)) != 0;
            ellipse(this.medalShape, x + <f64>i * 24, cy, 8, 8);
            this.medalPaint.color = lit
                ? Color.rgba(255, 200, 120, <i32>(230 * alpha))
                : Color.rgba(255, 232, 198, <i32>(34 * alpha));
            renderer.drawPath(this.medalShape, this.medalPaint);
            this.medalShape.reset();
        }
    }

    drawHowto(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        let cx = w * 0.5;
        let top = h * 0.10;
        this.faint.color = Color.rgba(255, 232, 198, <i32>(110 * alpha));
        this.dim.color = Color.rgba(255, 232, 198, <i32>(170 * alpha));
        if (this.howtoA.isEmpty) {
            this.howtoA.append("notes fall to the lantern ring", this.subStyle!);
            this.howtoB.append("tap or press the side it lands on", this.subStyle!);
            this.howtoC.append("hit 6 in a row", this.capStyle!);
        }
        this.drawAt(renderer, this.howtoA, cx, top, true);
        this.drawAt(renderer, this.howtoB, cx, top + 26, true);

        let left = this.pHowtoLeft != null ? <i32>this.pHowtoLeft!.value : 6;
        let text = left > 0 ? (<i64>left).toString() + " to go" : "well played";
        this.lastHowto = this.set(this.howtoLeft, text, this.lastHowto, this.capStyle!);
        this.drawAt(renderer, this.howtoLeft, cx, h * 0.86, true);
        this.drawPads(renderer, w, h, alpha, 2);

        this.drawButton(renderer, BTN_SKIP, w - 92, h * 0.055, 68, 34, "skip", true, alpha, live);
    }

    drawCalibrate(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        let cx = w * 0.5;
        let top = h * 0.10;
        this.dim.color = Color.rgba(255, 232, 198, <i32>(170 * alpha));
        this.faint.color = Color.rgba(255, 232, 198, <i32>(110 * alpha));
        if (this.calibTitle.isEmpty) {
            this.calibTitle.append("tap with the click", this.subStyle!);
            this.calibSub.append("nudge until the dot lands on the ring with the click", this.capStyle!);
            this.calibHint.append("← / → move 5 ms", this.capStyle!);
        }
        this.drawAt(renderer, this.calibTitle, cx, top, true);
        this.drawAt(renderer, this.calibSub, cx, top + 26, true);

        let ms = this.pOffset != null ? this.pOffset!.value : 0;
        let sign = ms >= 0 ? "+" : "−";
        let value = sign + (<i64>Math.abs(Math.round(ms))).toString() + " ms";
        this.accent.color = Color.rgba(255, 190, 120, <i32>(255 * alpha));
        this.lastCalib = this.set(this.calibValue, value, this.lastCalib, this.bigValueStyle!);
        this.drawAt(renderer, this.calibValue, cx, h * 0.24, true);
        this.drawAt(renderer, this.calibHint, cx, h * 0.24 + 42, true);

        let bw = 84;
        // Landscape: "done" rides 52 px below this row — clamp the row so it
        // stays on screen (mirrors buttonsFor).
        let by = Math.min(h * 0.87, h - 100);
        this.drawButton(renderer, BTN_MINUS, cx - bw - 70, by, bw, 40, "− earlier", true, alpha, live);
        this.drawButton(renderer, BTN_PLUS, cx + 70, by, bw, 40, "+ later", true, alpha, live);
        this.drawButton(renderer, BTN_DONE, cx - 40, by + 52, 80, 40, "done", true, alpha, live);
    }

    drawRide(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        let seconds = this.pSeconds != null ? this.pSeconds!.value : 0;
        let practice = board().practice;
        if (practice > 0) {
            this.drawPractice(renderer, w, h, practice, alpha);
        } else if (seconds < 0) {
            this.drawCountIn(renderer, w, h, seconds, alpha);
        } else {
            this.drawStats(renderer, w, h, alpha);
        }
        // The pads are the instrument on every ride: two drum medallions for
        // the lane pairs, four for Virtuoso. Drawn before the timing word so
        // a near-miss label stays readable over them.
        this.drawPads(renderer, w, h, alpha, board().lanes >= 4 ? 4 : 2);
        this.drawTiming(renderer, w, h, alpha);
        // The teaching line yields while the count-in owns the sky and while
        // practice copy already says what to do.
        if (practice == 0 && seconds >= 0) {
            this.drawRideHint(renderer, w, h, alpha);
            this.drawWakeToast(renderer, w, h, alpha);
        }
        // Small pause button, top centre, outside the lane corridor.
        this.drawPauseButton(renderer, w, alpha, live);
    }

    // Musician wake toast: one short mechanical sentence at the moment the
    // chorus changes. This is what turns the creature icons from decoration
    // into readable depth; it uses the same sky plate as the teaching line and
    // never enters the note corridor.
    drawWakeToast(renderer: Renderer, w: f64, h: f64, alpha: f64): void {
        let seq = this.pWakeSeq != null ? <i32>this.pWakeSeq!.value : 0;
        if (seq == 0) {
            this.lastWakeSeqSeen = -1;
            this.wakeToastAge = 99;
            return;
        }
        if (seq != this.lastWakeSeqSeen) {
            this.lastWakeSeqSeen = seq;
            this.wakeToastAge = 0;
            this.wakeToastWho = this.pWakeWho != null ? <i32>this.pWakeWho!.value : -1;
        }
        if (this.wakeToastAge >= 2.55) {
            return;
        }
        let who = this.wakeToastWho;
        let text = "THE CHORUS THICKENS";
        if (who == 0) {
            text = "FLOCK JOINS · FIRST LIGHT CHARGES FASTER";
        } else if (who == 1) {
            text = "WHALE JOINS · ONE MISS IS FORGIVEN";
        } else if (who == 2) {
            text = "BELLS JOIN · DAWNWAVES BURN BRIGHTER";
        } else if (who == 3) {
            text = "RINGERS JOIN · THE CITADEL ANSWERS";
        }
        let age = this.wakeToastAge;
        let fadeIn = Math.min(1, age / 0.16);
        let fadeOut = Math.min(1, (2.55 - age) / 0.42);
        let toastAlpha = clamp01(Math.min(fadeIn, fadeOut)) * alpha;
        if (toastAlpha <= 0.01) {
            return;
        }
        let rise = (1 - fadeIn) * 7;
        let y = (h < 560 ? h * 0.17 : h * 0.166) + rise;
        let width = who == 0 ? 314 : who == 1 ? 276 : who == 2 ? 292 : 250;
        this.scrimShape.reset();
        roundRect(this.scrimShape, w * 0.5 - width * 0.5, y - 8, width, 30, 15);
        this.panel.color = Color.rgba(7, 14, 38, <i32>(205 * toastAlpha));
        renderer.drawPath(this.scrimShape, this.panel);
        this.accent.color = Color.rgba(255, 214, 145, <i32>(238 * toastAlpha));
        this.lastWakeToast = this.set(this.wakeToast, text, this.lastWakeToast, this.capStyle!);
        this.drawAt(renderer, this.wakeToast, w * 0.5, y + 1, true);
    }

    // First-ride teaching line: only on Cruise, through the count-in and the
    // first four bars, then it clears by bar five and never returns. It sits
    // above the horizon so it never crosses the lane corridor or the HUD.
    drawRideHint(renderer: Renderer, w: f64, h: f64, alpha: f64): void {
        // Only on the live ride, and never while the timing word is saying
        // something more specific.
        if (this.pScreen == null || this.pScreen!.value != "ride") {
            return;
        }
        if (this.pTiming != null && this.pTiming!.value != "") {
            return;
        }
        let level = this.pLevel != null ? <i32>this.pLevel!.value : 1;
        if (level != 0) {
            return;
        }
        let bar = this.pBar != null ? <i32>this.pBar!.value : 0;
        if (bar >= 5) {
            return;
        }
        let mode = this.pHintMode != null ? <i32>this.pHintMode!.value : 1;
        let text = mode == 2 ? "LT / RT at the ring"
            : mode == 0 ? "tap left or right at the ring"
            : "A / K at the ring";
        this.lastHint = this.set(this.hintLine, text, this.lastHint, this.subStyle!);
        // Anchored clear of the sun halo; navy plate keeps it readable.
        let hintY = h < 560 ? h * 0.17 : h * 0.166;
        this.scrimShape.reset();
        roundRect(this.scrimShape, w * 0.5 - 118, hintY - 8, 236, 32, 15);
        this.panel.color = Color.rgba(4, 12, 35, <i32>(195 * alpha));
        renderer.drawPath(this.scrimShape, this.panel);
        this.dim.color = Color.rgba(255, 232, 198, <i32>(250 * alpha));
        this.drawAt(renderer, this.hintLine, w * 0.5, hintY, true);
    }

    // The instrument: paired miniature thumb harps ("glass pads") flanking
    // the rider near the bottom edge — two for the lane pairs, four for
    // Virtuoso. Every mode and the how-to use the same harps. A real press
    // sinks the harp a few px, a judged hit plucks its tines and lights it
    // for ~0.4 s, and the glass brightens as its note reaches the timing
    // window (and stays lit while held). During practice the target harp
    // breathes a lane-coloured radiance and the other pad dims.
    //
    // Placement vs Contract 5: the row sits entirely below the strike line
    // (0.80h), clear of the note corridor, and every harp lies inside the
    // lane zone Core judges (lane = floor(x / width * lanes)). Harps are NOT
    // pushed into the buttons list: Core hit-tests buttons before lane
    // zones, so registering them would swallow the strokes they advertise.

    // Brass and glass gradients are fixed per slot — built once, never
    // rebuilt per frame.
    ensureGlass(): void {
        if (this.glassReady) {
            return;
        }
        this.glassReady = true;
        this.brass.style = PaintStyle.fill;
        this.brass.gradient = Gradient.linear(point(-39, -47), point(26, 42), [
            GradientStop(0, Color.rgb(255, 241, 178)),
            GradientStop(0.24, Color.rgb(163, 93, 35)),
            GradientStop(0.47, Color.rgb(255, 224, 152)),
            GradientStop(0.69, Color.rgb(124, 60, 29)),
            GradientStop(1, Color.rgb(249, 191, 96)),
        ]);
        for (let slot = 0; slot < 4; slot++) {
            let cr = this.harpRed[slot];
            let cg = this.harpGreen[slot];
            let cb = this.harpBlue[slot];
            let p = this.glass[slot];
            p.style = PaintStyle.fill;
            p.gradient = Gradient.linear(point(-12, -41), point(10, 42), [
                GradientStop(0, Color.rgb(cr, cg, cb)),
                GradientStop(0.26, Color.rgb(<i32>(cr * 0.60), <i32>(cg * 0.60), <i32>(cb * 0.60))),
                GradientStop(0.56, Color.rgb(<i32>(cr * 0.24 + 8), <i32>(cg * 0.24 + 13), <i32>(cb * 0.24 + 36))),
                GradientStop(0.76, Color.rgb(9, 15, 37)),
                GradientStop(1, Color.rgb(<i32>(cr * 0.34 + 6), <i32>(cg * 0.34 + 10), <i32>(cb * 0.34 + 28))),
            ]);
        }
    }

    // Closed instrument profile in a 50-unit local frame: a tapered
    // soundboard with an asymmetric sloped crown, mirrored across x for the
    // high side (never mirror the label). Negative inset expands the outline
    // for radiance strokes.
    harpBody(path: Path, left: bool, inset: f64): void {
        let d = left ? 1.0 : -1.0;
        let s = (50.0 - inset) / 50.0;
        let x = s * d;
        path.reset();
        // Rive fills clockwise contours only; walk the mirrored crown in
        // reverse on the right-hand harp.
        if (!left) {
            path.moveTo(point(-46 * x, -31 * s));
            path.lineTo(point(-39 * x, 27 * s));
            path.cubicTo(point(-37 * x, 42 * s), point(-21 * x, 45 * s), point(0, 45 * s));
            path.cubicTo(point(21 * x, 45 * s), point(37 * x, 42 * s), point(39 * x, 27 * s));
            path.lineTo(point(46 * x, -19 * s));
            path.cubicTo(point(48 * x, -29 * s), point(45 * x, -35 * s), point(36 * x, -34 * s));
            path.cubicTo(point(14 * x, -31 * s), point(-1 * x, -36 * s), point(-28 * x, -46 * s));
            path.cubicTo(point(-38 * x, -49 * s), point(-46 * x, -46 * s), point(-46 * x, -31 * s));
            path.close();
            return;
        }
        path.moveTo(point(-46 * x, -31 * s));
        path.cubicTo(point(-46 * x, -46 * s), point(-38 * x, -49 * s), point(-28 * x, -46 * s));
        path.cubicTo(point(-1 * x, -36 * s), point(14 * x, -31 * s), point(36 * x, -34 * s));
        path.cubicTo(point(45 * x, -35 * s), point(48 * x, -29 * s), point(46 * x, -19 * s));
        path.lineTo(point(39 * x, 27 * s));
        path.cubicTo(point(37 * x, 42 * s), point(21 * x, 45 * s), point(0, 45 * s));
        path.cubicTo(point(-21 * x, 45 * s), point(-37 * x, 42 * s), point(-39 * x, 27 * s));
        path.close();
    }

    // One harp in local coordinates (50 = pad radius). The caller applies
    // the scale+translation transform; the label is drawn afterwards in
    // screen space so it is never mirrored.
    drawHarp(renderer: Renderer, slot: i32, left: bool, target: bool, glow: bool, held: bool, age: f64): void {
        let cr = this.harpRed[slot];
        let cg = this.harpGreen[slot];
        let cb = this.harpBlue[slot];
        let energy = clamp01(1.0 - age / 0.42);
        let d = left ? 1.0 : -1.0;

        // Contact shadow, shifted down.
        renderer.save();
        renderer.transform(Mat2D.withTranslation(0, 3));
        this.harpBody(this.harpPath, left, 0);
        this.inkPaint.color = Color.rgba(7, 9, 24, 150);
        renderer.drawPath(this.harpPath, this.inkPaint);
        renderer.restore();

        // Radiance: the practice target breathes slowly while waiting, a
        // scored hit rings out once. Soft wide stroke under a pin-sharp line.
        let ring = target ? 0.55 + 0.30 * Math.sin(this.clock * 5.2) : energy;
        if (ring > 0.02) {
            this.harpBody(this.harpPath, left, -(3.0 + 3.0 * ring));
            this.padRim.color = Color.rgba(cr, cg, cb, <i32>(120 * ring));
            this.padRim.thickness = 5.5;
            renderer.drawPath(this.harpPath, this.padRim);
            this.padRim.color = Color.rgba(
                <i32>Math.min(255, <f64>(cr + 90)), <i32>Math.min(255, <f64>(cg + 70)),
                <i32>Math.min(255, <f64>(cb + 50)), <i32>(210 * ring));
            this.padRim.thickness = 1.3;
            renderer.drawPath(this.harpPath, this.padRim);
        }

        // Gilded brass face with a dark ink bevel just outside it.
        this.harpBody(this.harpPath, left, 0);
        renderer.drawPath(this.harpPath, this.brass);
        this.harpBody(this.harpPath, left, -0.7);
        this.padRim.color = Color.rgba(12, 9, 26, 235);
        this.padRim.thickness = 0.9;
        renderer.drawPath(this.harpPath, this.padRim);

        // Cobalt / amber glass inset with a light line along the crown.
        this.harpBody(this.harpPath, left, 3.4);
        renderer.drawPath(this.harpPath, this.glass[slot]);
        this.harpBody(this.harpPath, left, 4.4);
        this.padRim.color = Color.rgba(255, 240, 214, glow ? 110 : 66);
        this.padRim.thickness = 0.8;
        renderer.drawPath(this.harpPath, this.padRim);

        // Lane light across the glass when due, held or just struck; the
        // bottom third stays dark so the modality label reads.
        let litAmt = Math.max(energy, glow ? (held ? 0.85 : 0.45) : 0.0);
        if (litAmt > 0.02) {
            this.harpBody(this.harpPath, left, 5.5);
            this.padFace.color = Color.rgba(cr, cg, cb, <i32>(65 * litAmt));
            renderer.drawPath(this.harpPath, this.padFace);
        }
        // Fine glint high on the glass.
        this.padShape.reset();
        ellipse(this.padShape, -26 * d, -33, 6.5, 2.2);
        this.padFace.color = Color.rgba(255, 246, 224, <i32>((glow ? 90 : 55)));
        renderer.drawPath(this.padShape, this.padFace);

        // Five graduated tines, plucked on a hit: they sway on the energy
        // envelope and settle within ~0.4 s.
        this.padRing.reset();
        this.padShape.reset();
        for (let j = 0; j < 5; j++) {
            let k = <f64>j;
            let x = (k - 2.0) * 12.0 * d;
            let top = -33.0 + 5.8 * k - 0.53 * k * k;
            let sway = 4.3 * energy * energy * Math.sin(age * (46.0 + k * 6.0) + 0.43 * k);
            this.padRing.moveTo(point(x, top));
            this.padRing.cubicTo(point(x + sway, top * 0.6), point(x + sway, 3), point(x, 9));
            ellipse(this.padShape, x, top, 2.8, 2.8);
        }
        this.padRim.color = Color.rgba(9, 12, 30, 235);
        this.padRim.thickness = 4.0;
        renderer.drawPath(this.padRing, this.padRim);
        this.padRim.color = Color.rgba(
            <i32>(cr * 0.45 + 140), <i32>(cg * 0.45 + 132), <i32>(cb * 0.45 + 120), 245);
        this.padRim.thickness = 1.9;
        renderer.drawPath(this.padRing, this.padRim);
        this.inkPaint.color = Color.rgba(255, 236, 190, 250);
        renderer.drawPath(this.padShape, this.inkPaint);

        // Brass bridge anchoring the tines, with a narrow lane-coloured
        // underline.
        this.padShape.reset();
        roundRect(this.padShape, -31, 7, 62, 3, 1.5);
        renderer.drawPath(this.padShape, this.brass);
        this.padShape.reset();
        roundRect(this.padShape, -30, 11.6, 60, 1.7, 0.85);
        this.padFace.color = Color.rgba(cr, cg, cb, 170);
        renderer.drawPath(this.padShape, this.padFace);
    }

    drawPads(renderer: Renderer, w: f64, h: f64, alpha: f64, lanes: i32): void {
        this.ensureGlass();
        let n = lanes >= 4 ? 4 : 2;
        let r = n == 4
            ? Math.min(40, Math.min(0.094 * w, 0.079 * h))
            : Math.min(53, Math.min(0.144 * w, 0.080 * h));
        let cy = h * 0.905;
        let buf = board();
        // Per-lane board state: a note inside the timing window brightens the
        // pad, a held note keeps it lit.
        let lit: StaticArray<bool> = new StaticArray<bool>(4);
        let held: StaticArray<bool> = new StaticArray<bool>(4);
        for (let i = 0; i < buf.count; i++) {
            let lane = buf.lane[i];
            if (lane < 0 || lane >= 4) {
                continue;
            }
            if (buf.state[i] == 1) {
                held[lane] = true;
            } else if (buf.ticksUntil[i] <= 2.5) {
                lit[lane] = true;
            }
        }
        let mode = this.pHintMode != null ? <i32>this.pHintMode!.value : 1;
        let words4 = mode == 2 ? ["LB", "LT", "RT", "RB"]
            : mode == 0 ? ["1", "2", "3", "4"]
            : ["D", "F", "J", "K"];
        let words2 = mode == 2 ? ["LT", "RT"]
            : mode == 0 ? ["LEFT", "RIGHT"]
            : ["A", "K"];
        for (let lane = 0; lane < n; lane++) {
            // Four lanes cluster toward the edges so the cyclist keeps the
            // centre of the causeway clear.
            let cx = n == 4
                ? (lane == 0 ? 0.12 : lane == 1 ? 0.335 : lane == 2 ? 0.665 : 0.88) * w
                : (lane == 0 ? 0.18 * w : 0.82 * w);
            let press = buf.pressAge[lane] < 0.25 ? 1 - buf.pressAge[lane] / 0.25 : 0;
            let py = cy + press * Math.min(3.5, r * 0.06);
            let target = buf.practice == lane + 1;
            let glow = lit[lane] || held[lane] || target;
            let slot = n == 4 ? lane : lane * 2;
            // During practice the waiting harp stays bright, the rest dim.
            let fade = buf.practice > 0 && !target ? 0.60 : 1.0;

            renderer.save();
            renderer.modulateOpacity(alpha * fade);
            renderer.transform(Mat2D.withScaleAndTranslation(
                <f32>(r / 50.0), <f32>(r / 50.0), <f32>cx, <f32>py));
            this.drawHarp(renderer, slot, lane * 2 < n, target, glow,
                held[lane], buf.hitAge[lane]);
            renderer.restore();

            // Modality label on the dark glass below the bridge.
            let word = n == 4 ? words4[lane] : words2[lane];
            if (word != this.lastPadLabels[lane]) {
                this.lastPadLabels[lane] = this.set(this.touchLabels[lane], word, this.lastPadLabels[lane], this.touchStyle!);
            }
            this.touchLabelPaint.color = Color.rgba(255, 240, 214, <i32>(240 * alpha * fade));
            this.drawAtScale(renderer, this.touchLabels[lane], cx, py + r * 0.27, true, Math.min(1, r / 50.0));
        }
    }

    // Practice copy over the sky while the road waits for the two strokes:
    // heading names the pad, subtitle explains, two marks show progress.
    drawPractice(renderer: Renderer, w: f64, h: f64, step: i32, alpha: f64): void {
        let cx = w * 0.5;
        let mode = this.pHintMode != null ? <i32>this.pHintMode!.value : 1;
        let tight = w < 330;
        let head = step == 1
            ? (mode == 2 ? "Press LT" : mode == 0 ? (tight ? "Tap LEFT" : "Tap the blue pad") : "Press A")
            : (mode == 2 ? "Now press RT" : mode == 0 ? (tight ? "Now tap RIGHT" : "Now tap the gold pad") : "Now press K");
        let sub = step == 1
            ? "Play two notes to start your ride"
            : "Then follow the notes to the rings";
        this.lastPracticeHead = this.set(this.practiceHead, head, this.lastPracticeHead, this.practiceStyle!);
        this.lastPracticeSub = this.set(this.practiceSub, sub, this.lastPracticeSub, this.practiceSubStyle!);
        let top = h < 560 ? h * 0.175 : Math.max(68, h * 0.112);
        let textScale = Math.min(1, w / 330);
        // Dark indigo plate behind the copy so it reads over the sky.
        let plateW = Math.min(w * 0.90, 360);
        this.scrimShape.reset();
        roundRect(this.scrimShape, cx - plateW * 0.5, top - 18, plateW, 106, 14);
        this.panel.color = Color.rgba(14, 10, 30, <i32>(128 * alpha));
        renderer.drawPath(this.scrimShape, this.panel);
        this.pale.color = Color.rgba(255, 232, 198, <i32>(255 * alpha));
        this.dim.color = Color.rgba(255, 232, 198, <i32>(190 * alpha));
        this.drawAtScale(renderer, this.practiceHead, cx, top, true, textScale);
        this.drawAtScale(renderer, this.practiceSub, cx, top + 34, true, textScale);
        // Two progress marks: the first fills once step one lands.
        this.padShape.reset();
        ellipse(this.padShape, cx - 12, top + 66, 4.5, 4.5);
        ellipse(this.padShape, cx + 12, top + 66, 4.5, 4.5);
        this.padFace.color = Color.rgba(255, 232, 198, <i32>(60 * alpha));
        renderer.drawPath(this.padShape, this.padFace);
        this.padShape.reset();
        ellipse(this.padShape, cx - 12, top + 66, 4.5, 4.5);
        this.padFace.color = Color.rgba(255, 200, 130, <i32>((step >= 2 ? 235 : 60) * alpha));
        renderer.drawPath(this.padShape, this.padFace);
    }

    drawPauseButton(renderer: Renderer, w: f64, alpha: f64, live: bool): void {
        let x = w * 0.5 - 17;
        let y = 14;
        if (live) {
            buttons().push(BTN_PAUSE, x, y, 34, 30, true);
        }
        this.pauseShape.reset();
        roundRect(this.pauseShape, x, y, 34, 30, 8);
        this.btnFill.color = Color.rgba(30, 22, 52, <i32>(120 * alpha));
        renderer.drawPath(this.pauseShape, this.btnFill);
        this.pauseShape.reset();
        if (board().practice > 0) {
            // Practice "pause" means back to routes: a chevron, not bars.
            this.pauseShape.moveTo(point(x + 20, y + 7));
            this.pauseShape.lineTo(point(x + 12, y + 15));
            this.pauseShape.lineTo(point(x + 20, y + 23));
        } else {
            this.pauseShape.moveTo(point(x + 12, y + 9));
            this.pauseShape.lineTo(point(x + 12, y + 21));
            this.pauseShape.moveTo(point(x + 22, y + 9));
            this.pauseShape.lineTo(point(x + 22, y + 21));
        }
        this.dim.color = Color.rgba(255, 232, 198, <i32>(150 * alpha));
        this.dim.style = PaintStyle.stroke;
        this.dim.thickness = 2.4;
        this.dim.cap = StrokeCap.round;
        renderer.drawPath(this.pauseShape, this.dim);
        this.dim.style = PaintStyle.fill;
    }

    drawCountIn(renderer: Renderer, w: f64, h: f64, seconds: f64, alpha: f64): void {
        let cx = w * 0.5;
        let compact = h < 560;
        let y = compact ? 55 : Math.max(60, h * 0.111);
        // The action is the instruction, on the same dark plate as practice.
        let plateW = Math.min(360, w * 0.94);
        this.scrimShape.reset();
        roundRect(this.scrimShape, cx - plateW * 0.5, y - 10, plateW, compact ? 96 : 106, 14);
        this.panel.color = Color.rgba(14, 10, 30, <i32>(175 * alpha));
        renderer.drawPath(this.scrimShape, this.panel);

        this.pale.color = Color.rgba(255, 238, 210, <i32>(255 * alpha));
        this.lastPracticeHead = this.set(this.practiceHead, "Play each note at its ring", this.lastPracticeHead, this.practiceStyle!);
        this.drawAtScale(renderer, this.practiceHead, cx, y + 2, true, Math.min(1, w / 370));

        // Which side fires first, in words a new rider can act on.
        let buf = board();
        let firstLane = -1;
        let best = 1e9;
        for (let i = 0; i < buf.count; i++) {
            if (buf.state[i] == 0 && buf.ticksUntil[i] > 0 && buf.ticksUntil[i] < best) {
                best = buf.ticksUntil[i];
                firstLane = buf.lane[i];
            }
        }
        let cueSide = firstLane < 0 ? "Match the colors"
            : buf.lanes >= 4 ? "Lane " + (<i64>(firstLane + 1)).toString() + " first"
            : firstLane == 0 ? "Blue first" : "Gold first";
        this.lastCountHint = this.set(this.countHint, cueSide, this.lastCountHint, this.practiceSubStyle!);
        this.dim.color = Color.rgba(255, 232, 198, <i32>(235 * alpha));
        this.drawAt(renderer, this.countHint, cx, y + 32, true);

        let countIn = this.pCountIn != null ? this.pCountIn!.value : 4;
        let progress = clamp01(1 - (-seconds) / Math.max(countIn, 0.001));
        let lit = <i32>Math.floor(progress * 8);
        let gap = 20;
        let left = cx - gap * 3.5;
        this.tickLit.reset();
        this.tickDim.reset();
        for (let i = 0; i < 8; i++) {
            let path = i < lit ? this.tickLit : this.tickDim;
            let x = left + <f64>i * gap;
            path.moveTo(point(x - 2.4, y + 58));
            path.lineTo(point(x + 2.4, y + 58));
            path.lineTo(point(x + 2.4, y + 70));
            path.lineTo(point(x - 2.4, y + 70));
            path.close();
        }
        this.faint.color = Color.rgba(255, 232, 198, <i32>(80 * alpha));
        renderer.drawPath(this.tickDim, this.faint);
        this.accent.color = Color.rgba(255, 190, 120, <i32>(230 * alpha));
        renderer.drawPath(this.tickLit, this.accent);
    }

    // Dawn tug-of-war bloom, left HUD shelf: eight rays fill with the live
    // dawn value, settle warm on recovery, and drain toward cold blue under
    // duskRelapse. A clean-phrase cast pulses a short ring; it never enters
    // the note corridor.
    drawDawnBloom(renderer: Renderer, w: f64, h: f64, alpha: f64, top: f64): void {
        let dawn = this.pDawn != null ? clamp01(this.pDawn!.value) : 0;
        let dusk = clamp01(this.duskSmooth);
        let waveSeq = this.pWaveSeq != null ? <i32>this.pWaveSeq!.value : 0;
        if (waveSeq == 0) {
            this.lastWaveSeq = 0;
            this.wavePulseAge = 99;
        } else if (waveSeq != this.lastWaveSeq) {
            if (this.lastWaveSeq >= 0) {
                this.wavePulseAge = 0;
            }
            this.lastWaveSeq = waveSeq;
        }
        let cx = 31;
        let cy = top + (h < 560 ? 86 : 78);
        // Dark glass bed keeps the small bloom readable over sky and road.
        this.padShape.reset();
        ellipse(this.padShape, cx, cy, 17, 17);
        this.panel.color = Color.rgba(14, 10, 30, <i32>((64 + 42 * dawn) * alpha));
        renderer.drawPath(this.padShape, this.panel);

        // Dim base rays, then the earned warm rays on top.
        this.padRing.reset();
        for (let i = 0; i < 8; i++) {
            let a = -Math.PI * 0.5 + <f64>i * Math.PI * 0.25 + 0.10 * Math.sin(this.clock * 0.7);
            let ca = Math.cos(a);
            let sa = Math.sin(a);
            this.padRing.moveTo(point(cx + ca * 7.4, cy + sa * 7.4));
            this.padRing.lineTo(point(cx + ca * 11.6, cy + sa * 11.6));
        }
        this.faint.color = Color.rgba(<i32>(255 - 70 * dusk), <i32>(232 - 24 * dusk), <i32>(198 + 50 * dusk), <i32>((44 + 10 * (1 - dusk)) * alpha));
        this.faint.style = PaintStyle.stroke;
        this.faint.thickness = 2.1;
        this.faint.cap = StrokeCap.round;
        renderer.drawPath(this.padRing, this.faint);

        let litCount = <i32>Math.floor(dawn * 8.0 + 0.0001);
        if (litCount > 0) {
            this.padRing.reset();
            for (let i = 0; i < litCount && i < 8; i++) {
                let a = -Math.PI * 0.5 + <f64>i * Math.PI * 0.25 + 0.10 * Math.sin(this.clock * 0.7);
                let ca = Math.cos(a);
                let sa = Math.sin(a);
                this.padRing.moveTo(point(cx + ca * 7.4, cy + sa * 7.4));
                this.padRing.lineTo(point(cx + ca * 14.2, cy + sa * 14.2));
            }
            this.accent.style = PaintStyle.stroke;
            this.accent.thickness = 2.3;
            this.accent.cap = StrokeCap.round;
            this.accent.color = Color.rgba(<i32>(255 - 100 * dusk), <i32>(200 - 20 * dusk), <i32>(116 + 86 * dusk), <i32>((198 - 90 * dusk) * alpha));
            renderer.drawPath(this.padRing, this.accent);
            this.accent.style = PaintStyle.fill;
            this.accent.thickness = 1;
        }

        // Warm heart of the bloom: dim seed at dusk, bright sun at full dawn.
        let heartR = 2.8 + 2.4 * dawn;
        this.padShape.reset();
        ellipse(this.padShape, cx, cy, heartR, heartR);
        this.accent.color = Color.rgba(<i32>(255 - 110 * dusk), <i32>(205 - 30 * dusk), <i32>(128 + 84 * dusk), <i32>((120 + 130 * dawn) * (1 - 0.45 * dusk) * alpha));
        renderer.drawPath(this.padShape, this.accent);

        // Cast pulse: a small ring expands from the bloom on every Dawnwave.
        if (this.wavePulseAge < 0.9) {
            let t = this.wavePulseAge / 0.9;
            let power = this.pWavePower != null ? Math.max(1, this.pWavePower!.value) : 1;
            let r = 17 + (7 + 4 * Math.min(power, 2.5)) * t;
            this.padShape.reset();
            ellipse(this.padShape, cx, cy, r, r);
            this.accent.style = PaintStyle.stroke;
            this.accent.thickness = 1.7;
            this.accent.color = Color.rgba(255, 210, 132, <i32>((1 - t) * 150 * alpha));
            renderer.drawPath(this.padShape, this.accent);
            this.accent.style = PaintStyle.fill;
            this.accent.thickness = 1;
        }
        if (this.dawnCaption.isEmpty) {
            this.dawnCaption.append("DAWN", this.capStyle!);
        }
        this.faint.color = Color.rgba(<i32>(255 - 70 * dusk), <i32>(232 - 24 * dusk), <i32>(198 + 50 * dusk), <i32>((150 - 55 * dusk) * alpha));
        this.drawAt(renderer, this.dawnCaption, cx, cy + 21, true);
        this.faint.style = PaintStyle.fill;
        this.faint.thickness = 1;
    }

    // First Light sigil shelf, top right. This is deliberately simple script
    // geometry for now: it establishes the state contract and touch target so
    // the hand-refined Rive Editor version can replace it without changing
    // gameplay. Eight rays fill with accurate play; READY pulses but never
    // covers the note corridor.
    drawFirstLightSigil(renderer: Renderer, w: f64, h: f64, alpha: f64, top: f64): void {
        let charge = this.pSprintCharge != null ? clamp01(this.pSprintCharge!.value) : 0;
        let active = this.pFirstLightActive != null
            ? this.pFirstLightActive!.value > 0.5
            : (this.pSprinting != null && this.pSprinting!.value);
        let ready = this.pFirstLightReady != null
            ? this.pFirstLightReady!.value > 0.5
            : (!active && charge >= 0.995);
        // Landscape/compact: the top-right accuracy and multiplier share the
        // shelf, so the sigil moves left of them instead of overprinting.
        let compact = h < 560;
        let cx = compact ? w - 140 : w - 45;
        let cy = compact ? top + 6 : 31;

        // Dark glass bed makes the small target readable over sky and road.
        this.padShape.reset();
        ellipse(this.padShape, cx, cy, 21, 21);
        this.panel.color = Color.rgba(14, 10, 30, <i32>((ready || active || charge > 0.03 ? 118 : 54) * alpha));
        renderer.drawPath(this.padShape, this.panel);

        // Center sun: dim seed while charging, warm when ready, hot when cast.
        let centerR = 5.2 + charge * 2.2 + (active ? 1.4 : 0);
        this.padShape.reset();
        ellipse(this.padShape, cx, cy, centerR, centerR);
        if (active) {
            this.accent.color = Color.rgba(255, 226, 158, <i32>(245 * alpha));
        } else if (ready) {
            this.accent.color = Color.rgba(255, 205, 112, <i32>((205 + 45 * Math.sin(this.clock * 8.0)) * alpha));
        } else {
            this.accent.color = Color.rgba(255, 188, 105, <i32>((52 + 145 * charge) * alpha));
        }
        renderer.drawPath(this.padShape, this.accent);

        // Eight charging rays around the sun. They are short round strokes,
        // brightening one by one so the meter reads at phone size.
        this.padRing.reset();
        let lit = <i32>Math.floor(charge * 8.0 + 0.0001);
        for (let i = 0; i < 8; i++) {
            let a = -Math.PI * 0.5 + <f64>i * Math.PI * 0.25;
            let ca = Math.cos(a);
            let sa = Math.sin(a);
            this.padRing.moveTo(point(cx + ca * 10.5, cy + sa * 10.5));
            this.padRing.lineTo(point(cx + ca * 15.4, cy + sa * 15.4));
        }
        this.faint.color = Color.rgba(255, 232, 198, <i32>(58 * alpha));
        this.faint.style = PaintStyle.stroke;
        this.faint.thickness = 2.1;
        this.faint.cap = StrokeCap.round;
        renderer.drawPath(this.padRing, this.faint);
        this.faint.style = PaintStyle.fill;
        this.faint.thickness = 1;
        if (lit > 0 || ready || active) {
            this.padRing.reset();
            let rays = active || ready ? 8 : lit;
            for (let i = 0; i < rays; i++) {
                let a = -Math.PI * 0.5 + <f64>i * Math.PI * 0.25;
                let ca = Math.cos(a);
                let sa = Math.sin(a);
                this.padRing.moveTo(point(cx + ca * 10.5, cy + sa * 10.5));
                this.padRing.lineTo(point(cx + ca * 15.4, cy + sa * 15.4));
            }
            this.accent.style = PaintStyle.stroke;
            this.accent.thickness = ready || active ? 2.7 : 2.2;
            this.accent.cap = StrokeCap.round;
            this.accent.color = active
                ? Color.rgba(255, 232, 160, <i32>(245 * alpha))
                : Color.rgba(255, 194, 105, <i32>((ready ? 235 : 170) * alpha));
            renderer.drawPath(this.padRing, this.accent);
            this.accent.style = PaintStyle.fill;
            this.accent.thickness = 1;
        }

        if (ready || active) {
            // A thin overshooting outer pulse marks the actionable state. It
            // stays inside the HUD shelf and never enters the note corridor.
            let pulse = active ? 0.85 : 0.5 + 0.5 * Math.sin(this.clock * 6.5);
            this.padShape.reset();
            ellipse(this.padShape, cx, cy, 18.5 + pulse * 2.8, 18.5 + pulse * 2.8);
            this.accent.style = PaintStyle.stroke;
            this.accent.thickness = 1.4;
            this.accent.color = Color.rgba(255, 214, 135, <i32>((active ? 150 : 90 + 90 * pulse) * alpha));
            renderer.drawPath(this.padShape, this.accent);
            this.accent.style = PaintStyle.fill;
            this.accent.thickness = 1;
        }
    }

    drawStats(renderer: Renderer, w: f64, h: f64, alpha: f64): void {
        let score = this.pScore != null ? <i64>this.pScore!.value : 0;
        let streak = this.pStreak != null ? <i32>this.pStreak!.value : 0;
        let mult = this.pMult != null ? this.pMult!.value : 1;
        let acc = this.pAcc != null ? this.pAcc!.value : 1;
        let top = h * 0.072;

        this.pale.color = Color.rgba(255, 232, 198, <i32>(255 * alpha));
        this.dim.color = Color.rgba(255, 232, 198, <i32>(158 * alpha));
        this.accent.color = Color.rgba(255, 190, 120, <i32>(255 * alpha));

        let hitSeq = this.pHitSeq != null ? <i32>this.pHitSeq!.value : 0;
        if (hitSeq != this.lastHitSeq) {
            if (this.lastHitSeq >= 0) {
                this.scorePop = 0;
            }
            this.lastHitSeq = hitSeq;
        }
        let pop = this.scorePop < 0.16 ? 1 + 0.10 * (1 - this.scorePop / 0.16) : 1;

        this.lastScore = this.set(this.score, score.toString(), this.lastScore, this.scoreStyle!);
        this.drawAtScale(renderer, this.score, 24, top, false, pop);

        if (streak > 0) {
            this.lastStreak = this.set(this.streak, (<i64>streak).toString() + " STREAK", this.lastStreak, this.smallStyle!);
            this.drawAt(renderer, this.streak, 26, top + 36, false);
        }
        let encoreLoop = this.pEncoreLoop != null ? <i32>this.pEncoreLoop!.value : 0;
        if (encoreLoop > 0) {
            this.lastEncore = this.set(this.encore, "ENCORE ×" + (<i64>encoreLoop).toString(), this.lastEncore, this.smallStyle!);
            this.accent.color = Color.rgba(255, 200, 130, <i32>(210 * alpha));
            this.drawAt(renderer, this.encore, 26, top + 56, false);
        }

        let pct = Math.round(acc * 1000) / 10;
        this.lastAcc = this.set(this.acc, pct.toString() + "%", this.lastAcc, this.accStyle!);
        this.drawRight(renderer, this.acc, w - 24, top + 4);

        let m = Math.round(mult * 10) / 10;
        this.lastMult = this.set(this.mult, "×" + m.toString(), this.lastMult, this.multStyle!);
        this.drawRight(renderer, this.mult, w - 24, top + 34);

        // Dawn tug-of-war bloom, then First Light: the charged sigil shelf is
        // always visible; READY and active states get words under the
        // multiplier, while the cast entry keeps the old ring burst.
        this.drawDawnBloom(renderer, w, h, alpha, top);
        this.drawFirstLightSigil(renderer, w, h, alpha, top);
        let sprinting = this.pSprinting != null && this.pSprinting!.value;
        let firstActive = this.pFirstLightActive != null && this.pFirstLightActive!.value > 0.5;
        let firstReady = this.pFirstLightReady != null && this.pFirstLightReady!.value > 0.5;
        if (sprinting != this.sprintingSeen) {
            if (sprinting) {
                this.sprintAge = 0;
            }
            this.sprintingSeen = sprinting;
        }
        if (sprinting || firstActive || firstReady) {
            let pulse = 0.5 + 0.5 * Math.sin(this.clock * (firstActive || sprinting ? 14 : 7));
            this.accent.color = Color.rgba(255, 208, 150, <i32>((170 + pulse * 70) * alpha));
            let label = "FIRST LIGHT READY";
            if (firstActive || sprinting) {
                let left = this.pFirstLightLeft != null ? Math.max(0, this.pFirstLightLeft!.value) : 0;
                let secs = Math.round(left * 10) / 10;
                label = "FIRST LIGHT ×2 · " + secs.toString() + "s";
            } else {
                let mode = this.pHintMode != null ? <i32>this.pHintMode!.value : 1;
                label = "FIRST LIGHT READY · " + (mode == 0 ? "TAP SIGIL" : mode == 2 ? "SOUTH" : "SPACE");
            }
            this.lastSprintLabel = this.set(this.sprintLabel, label, this.lastSprintLabel, this.sprintStyle!);
            this.drawRight(renderer, this.sprintLabel, w - 24, top + 62);
        }
        if (this.sprintAge < 0.55) {
            let t = this.sprintAge / 0.55;
            let ease = 1 - (1 - t) * (1 - t);
            this.medalShape.reset();
            ellipse(this.medalShape, w * 0.5, h * 0.8, 46 + 250 * ease, 46 + 250 * ease);
            this.accent.style = PaintStyle.stroke;
            this.accent.thickness = 3;
            this.accent.color = Color.rgba(255, 200, 130, <i32>((1 - t) * 170 * alpha));
            renderer.drawPath(this.medalShape, this.accent);
            this.accent.style = PaintStyle.fill;
            this.accent.thickness = 1;
        }

        // Progress: a thin line to the citadel along the top edge.
        let progress = this.pProgress != null ? clamp01(this.pProgress!.value) : 0;
        this.progressShape.reset();
        this.progressShape.moveTo(point(w * 0.2, 6));
        this.progressShape.lineTo(point(w * 0.8, 6));
        this.faint.color = Color.rgba(255, 232, 198, <i32>(60 * alpha));
        this.faint.style = PaintStyle.stroke;
        this.faint.thickness = 2;
        renderer.drawPath(this.progressShape, this.faint);
        this.progressShape.reset();
        this.progressShape.moveTo(point(w * 0.2, 6));
        this.progressShape.lineTo(point(w * 0.2 + w * 0.6 * progress, 6));
        this.accent.color = Color.rgba(255, 190, 120, <i32>(200 * alpha));
        this.accent.style = PaintStyle.stroke;
        this.accent.thickness = 2;
        renderer.drawPath(this.progressShape, this.accent);
        this.faint.style = PaintStyle.fill;
        this.accent.style = PaintStyle.fill;

        // Ghost of the best run: best score on the left, live delta on the right.
        let ghostBest = this.pGhostBest != null ? <i64>this.pGhostBest!.value : 0;
        if (ghostBest > 0 && this.pScreen != null && this.pScreen!.value == "ride") {
            let delta = this.pGhostDelta != null ? <i32>this.pGhostDelta!.value : 0;
            let gbestText = "BEST " + ghostBest.toString();
            this.lastGhostBest = this.set(this.ghostBest, gbestText, this.lastGhostBest, this.capStyle!);
            this.faint.color = Color.rgba(255, 232, 198, <i32>(120 * alpha));
            this.drawAt(renderer, this.ghostBest, w * 0.2, 12, false);
            let sign = delta >= 0 ? "+" : "";
            let dtext = sign + (<i64>delta).toString();
            this.lastGhostDelta = this.set(this.ghostDelta, dtext, this.lastGhostDelta, this.capStyle!);
            this.accent.color = delta >= 0
                ? Color.rgba(255, 200, 130, <i32>(200 * alpha))
                : Color.rgba(255, 232, 198, <i32>(120 * alpha));
            this.drawRight(renderer, this.ghostDelta, w * 0.8, 12);
        }

        this.drawChorus(renderer, w, h, alpha, this.frameSeconds);
    }

    // One portrait disc per musician, glyphs by the fixed musician order
    // (0 flock, 1 whale, 2 moths, 3 ringers): dim asleep, lit and pulsing on
    // the beat when awake, a ring burst at the moment of waking and a droop
    // when one falls asleep.
    awakeSeen: StaticArray<bool> = new StaticArray<bool>(6);
    awakeInit: bool = false;
    burstAge: StaticArray<f64> = new StaticArray<f64>(6);
    droopAge: StaticArray<f64> = new StaticArray<f64>(6);

    drawChorus(renderer: Renderer, w: f64, h: f64, alpha: f64, seconds: f64): void {
        let total = this.pChorusTotal != null ? <i32>this.pChorusTotal!.value : 0;
        if (total <= 0) {
            return;
        }
        if (!this.awakeInit) {
            for (let k = 0; k < 6; k++) {
                this.awakeSeen[k] = false;
                this.burstAge[k] = 9;
                this.droopAge[k] = 9;
            }
            this.awakeInit = true;
        }
        let phase = this.pBeat != null ? clamp01(this.pBeat!.value) : 0;
        let pulse = 1 - phase;
        let cy = h < 560 ? 68 : Math.max(78, h * 0.105);
        let gap = 34;
        let left = w * 0.5 - (total - 1) * gap * 0.5;
        for (let i = 0; i < total && i < 6; i++) {
            let awake = this.pAwake[i] != null && this.pAwake[i]!.value > 0;
            if (awake != this.awakeSeen[i]) {
                if (awake) {
                    this.burstAge[i] = 0;
                } else {
                    this.droopAge[i] = 0;
                }
                this.awakeSeen[i] = awake;
            }
            this.burstAge[i] += seconds;
            this.droopAge[i] += seconds;
            let burst = this.burstAge[i];
            let droop = this.droopAge[i];
            let droopY = droop < 0.3 ? Math.sin(Math.PI * droop / 0.3) * 2.5 : 0;
            let cx = left + <f64>i * gap;
            this.dotShape.reset();
            ellipse(this.dotShape, cx, cy, 11, 11);
            let glow = awake ? 150 + <i32>(pulse * 90) : 40;
            this.accent.color = Color.rgba(255, 190, 120, <i32>(<f64>glow * alpha));
            renderer.drawPath(this.dotShape, this.accent);
            // the wake burst: a ring that opens and fades over half a second
            if (burst < 0.5) {
                let bt = burst / 0.5;
                this.dotShape.reset();
                ellipse(this.dotShape, cx, cy, 11 + bt * 12, 11 + bt * 12);
                this.halo.style = PaintStyle.stroke;
                this.halo.thickness = 1.6;
                this.halo.color = Color.rgba(255, 216, 150, <i32>((1 - bt) * 220 * alpha));
                renderer.drawPath(this.dotShape, this.halo);
            }
            let gy = cy + droopY;
            this.dotShape.reset();
            if (i == 0) {
                // flock: a bird chevron with a wingbeat flick on the beat
                let wing = awake ? pulse * 1.6 : 0;
                this.dotShape.moveTo(point(cx - 7, gy + 1 + wing));
                this.dotShape.cubicTo(point(cx - 3, gy - 4 - wing), point(cx - 1, gy - 5 - wing), point(cx, gy - 1));
                this.dotShape.cubicTo(point(cx + 1, gy - 5 - wing), point(cx + 3, gy - 4 - wing), point(cx + 7, gy + 1 + wing));
                this.dotShape.cubicTo(point(cx + 3, gy - 1), point(cx - 3, gy - 1), point(cx - 7, gy + 1 + wing));
            } else if (i == 1) {
                // whale tail: two lobes
                this.dotShape.moveTo(point(cx - 7, gy + 3));
                this.dotShape.cubicTo(point(cx - 8, gy - 5), point(cx - 2, gy - 7), point(cx, gy));
                this.dotShape.cubicTo(point(cx + 2, gy - 7), point(cx + 8, gy - 5), point(cx + 7, gy + 3));
                this.dotShape.cubicTo(point(cx + 3, gy + 2), point(cx - 3, gy + 2), point(cx - 7, gy + 3));
            } else if (i == 2) {
                // moth: two wing triangles and a body dash
                this.dotShape.moveTo(point(cx, gy - 1));
                this.dotShape.cubicTo(point(cx - 3, gy - 6), point(cx - 7, gy - 6), point(cx - 6, gy - 1));
                this.dotShape.cubicTo(point(cx - 5, gy + 3), point(cx - 2, gy + 3), point(cx, gy));
                this.dotShape.cubicTo(point(cx + 2, gy + 3), point(cx + 5, gy + 3), point(cx + 6, gy - 1));
                this.dotShape.cubicTo(point(cx + 7, gy - 6), point(cx + 3, gy - 6), point(cx, gy - 1));
            } else {
                // ringers: a bell with a clapper dot
                this.dotShape.moveTo(point(cx - 5, gy + 3));
                this.dotShape.cubicTo(point(cx - 5, gy - 2), point(cx - 3, gy - 5), point(cx, gy - 5));
                this.dotShape.cubicTo(point(cx + 3, gy - 5), point(cx + 5, gy - 2), point(cx + 5, gy + 3));
                this.dotShape.lineTo(point(cx - 5, gy + 3));
                this.dotShape.moveTo(point(cx - 1, gy + 4.5));
                this.dotShape.lineTo(point(cx + 1, gy + 4.5));
            }
            this.pale.color = awake
                ? Color.rgba(20, 14, 34, <i32>(230 * alpha))
                : Color.rgba(255, 232, 198, <i32>(60 * alpha));
            renderer.drawPath(this.dotShape, this.pale);
        }
    }

    // Near-misses say which way they went, on a navy lozenge clear of the
    // pads and below the count-in plate.
    drawTiming(renderer: Renderer, w: f64, h: f64, alpha: f64): void {
        let seconds = this.pSeconds != null ? this.pSeconds!.value : 0;
        let text = seconds >= 0 && this.pTiming != null ? this.pTiming!.value : "";
        if (text == "") {
            this.lastTiming = "";
            this.lastTimingText = "";
            return;
        }
        if (text != this.lastTimingText) {
            this.timingAge = 0;
            this.lastTimingText = text;
        }
        let spring = this.timingAge < 0.14 ? 1 + 0.28 * (1 - this.timingAge / 0.14) : 1;
        let fade = this.timingAge < 0.5 ? 1 : Math.max(0.35, 1 - (this.timingAge - 0.5) * 1.6);
        let cx = w * 0.5;
        let ty = h * (h < 560 ? 0.33 : 0.235);
        this.scrimShape.reset();
        roundRect(this.scrimShape, cx - 96, ty - 14, 192, 28, 14);
        this.panel.color = Color.rgba(14, 10, 30, <i32>(190 * alpha * fade));
        renderer.drawPath(this.scrimShape, this.panel);
        this.accent.color = Color.rgba(255, 208, 150, <i32>(225 * alpha * fade));
        this.lastTiming = this.set(this.timing, text, this.lastTiming, this.timingStyle!);
        this.drawAtScale(renderer, this.timing, cx, ty, true, spring);
    }

    drawPause(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        this.scrimShape.reset();
        this.scrimShape.moveTo(point(0, 0));
        this.scrimShape.lineTo(point(w, 0));
        this.scrimShape.lineTo(point(w, h));
        this.scrimShape.lineTo(point(0, h));
        this.scrimShape.close();
        this.panel.color = Color.rgba(12, 9, 24, <i32>(170 * alpha));
        renderer.drawPath(this.scrimShape, this.panel);

        let cx = w * 0.5;
        let top = h * 0.3;
        this.pale.color = Color.rgba(255, 232, 198, <i32>(255 * alpha));
        let idle = board().idlePause;
        this.lastPaused = this.set(this.pausedLabel, idle ? "Ride paused" : "PAUSED", this.lastPaused, this.doneStyle!);
        this.drawAt(renderer, this.pausedLabel, cx, top, true);
        this.faint.color = Color.rgba(255, 232, 198, <i32>(110 * alpha));
        let fallback = this.pClockState != null && this.pClockState!.value == 2;
        let subText = idle ? "No taps detected. Resume to play."
            : fallback ? "resume gives you a second"
            : "resume counts you back in";
        this.lastPausedSub = this.set(this.pausedSub, subText, this.lastPausedSub, this.capStyle!);
        this.faint.color = Color.rgba(255, 232, 198, <i32>(230 * alpha));
        this.drawAt(renderer, this.pausedSub, cx, top + 40, true);

        let bw = Math.min(w * 0.62, 260);
        let by = h * 0.44;
        let bh = 48;
        this.drawButton(renderer, BTN_RESUME, cx - bw * 0.5, by, bw, bh, "resume", true, alpha, live);
        this.drawButton(renderer, BTN_RESTART, cx - bw * 0.5, by + bh + 12, bw, bh, "restart", true, alpha, live);
        this.drawButton(renderer, BTN_QUIT, cx - bw * 0.5, by + (bh + 12) * 2, bw, bh, "levels", true, alpha, live);
    }

    drawResults(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        this.scrimShape.reset();
        this.scrimShape.moveTo(point(0, 0));
        this.scrimShape.lineTo(point(w, 0));
        this.scrimShape.lineTo(point(w, h));
        this.scrimShape.lineTo(point(0, h));
        this.scrimShape.close();
        this.panel.color = Color.rgba(12, 9, 24, <i32>(150 * alpha));
        renderer.drawPath(this.scrimShape, this.panel);

        let cx = w * 0.5;
        // Compact spacing in landscape so the medals clear the buttons.
        let compact = h < 560;
        let top = compact ? h * 0.08 : h * 0.22;
        this.pale.color = Color.rgba(255, 232, 198, <i32>(255 * alpha));
        this.accent.color = Color.rgba(255, 190, 120, <i32>(255 * alpha));
        this.dim.color = Color.rgba(255, 232, 198, <i32>(158 * alpha));
        // A full-chorus finish names what the player did; anything else is a
        // finished ride.
        let medalsNow = this.pMedals != null ? <i32>this.pMedals!.value : 0;
        let doneText = medalsNow == 0 ? "TRY THE PADS"
            : (medalsNow & 4) != 0 ? "YOU WOKE THE MORNING" : "RIDE COMPLETE";
        this.lastDone = this.set(this.done, doneText, this.lastDone, this.doneStyle!);
        let doneBounds = this.done.bounds();
        let doneWidth = doneBounds.v1.x - doneBounds.v0.x;
        let doneScale = doneWidth > 0 ? Math.min(1, (w * 0.92) / doneWidth) : 1;
        this.drawAtScale(renderer, this.done, cx, top, true, doneScale);

        // Score and accuracy count up over the first 0.6 s of the results.
        let rt = this.pResultsT != null ? this.pResultsT!.value : 0;
        let up = clamp01(rt / 0.6);
        let easeUp = 1 - (1 - up) * (1 - up) * (1 - up);
        let scoreFull = this.pScore != null ? <i64>this.pScore!.value : 0;
        let score = <i64>Math.round(<f64>scoreFull * easeUp);
        this.lastDoneScore = this.set(this.doneScore, score.toString(), this.lastDoneScore, this.doneScoreStyle!);
        this.drawAt(renderer, this.doneScore, cx, top + (compact ? 36 : 48), true);

        let accFull = this.pAcc != null ? this.pAcc!.value : 0;
        let acc = accFull * easeUp;
        let pct = Math.round(acc * 1000) / 10;
        this.lastDoneAcc = this.set(this.doneAcc, pct.toString() + "% accuracy", this.lastDoneAcc, this.doneAccStyle!);
        this.drawAt(renderer, this.doneAcc, cx, top + (compact ? 88 : 116), true);

        let line = this.pResult != null ? this.pResult!.value : "";
        let woken = this.pWorldWoken != null ? this.pWorldWoken!.value : 0;
        this.faint.color = Color.rgba(255, 232, 198, <i32>(110 * alpha));
        if (woken > 0.01) {
            let gradeValue = this.pDawnGrade != null ? <i32>this.pDawnGrade!.value : 0;
            let gradeName = gradeValue >= 3 ? "FIRST LIGHT" : gradeValue == 2 ? "SUNRISE" : gradeValue == 1 ? "DAWN" : "DUSK";
            let clean = this.pCleanPhrases != null ? <i32>this.pCleanPhrases!.value : 0;
            let awakeCount = this.pMusiciansAwake != null ? <i32>this.pMusiciansAwake!.value : 0;
            let total = this.pChorusTotal != null ? <i32>this.pChorusTotal!.value : 0;
            let wokenText = gradeName + " · " + (Math.round(woken * 10) / 10).toString() + "% WOKEN"
                + " · " + (<i64>clean).toString() + " CLEAN";
            if (total > 0) {
                wokenText += " · " + (<i64>awakeCount).toString() + "/" + (<i64>total).toString() + " MUSICIANS";
            }
            this.lastWorldWoken = this.set(this.worldWokenLabel, wokenText, this.lastWorldWoken, this.portraitStyle!);
            this.accent.color = Color.rgba(255, 205, 135, <i32>(210 * alpha));
            let bounds = this.worldWokenLabel.bounds();
            let textW = bounds.v1.x - bounds.v0.x;
            let textScale = textW > 0 ? Math.min(1, (w * 0.92) / textW) : 1;
            this.drawAtScale(renderer, this.worldWokenLabel, cx, top + (compact ? 110 : 146), true, textScale);
        } else if (line != "") {
            this.lastResult = this.set(this.doneLine, line, this.lastResult, this.lineStyle!);
            this.drawAt(renderer, this.doneLine, cx, top + (compact ? 110 : 146), true);
        }

        // The chorus row: who was awake at the end, in musician order.
        let total = this.pChorusTotal != null ? <i32>this.pChorusTotal!.value : 0;
        if (total > 0) {
            let gap = 30;
            let left = cx - (total - 1) * gap * 0.5;
            let ry = top + (compact ? 134 : 172);
            for (let i = 0; i < total && i < 6; i++) {
                let awake = this.pAwake[i] != null && this.pAwake[i]!.value > 0;
                let dx = left + <f64>i * gap;
                this.medalShape.reset();
                ellipse(this.medalShape, dx, ry, 9, 9);
                this.medalPaint.color = awake
                    ? Color.rgba(255, 190, 120, <i32>(200 * alpha))
                    : Color.rgba(255, 232, 198, <i32>(36 * alpha));
                renderer.drawPath(this.medalShape, this.medalPaint);
            }
            if (this.chorusCap.isEmpty) {
                this.chorusCap.append("CHORUS", this.capStyle!);
            }
            this.faint.color = Color.rgba(255, 232, 198, <i32>(100 * alpha));
            this.drawAt(renderer, this.chorusCap, cx, ry + 20, true);
        }

        // Three hand-drawn medal slots strike in one after another: the art is
        // the Medal1..3 Nodes in scene.rml (bound to artMedal1..3, 110 apart to
        // match the drawn spacing), so the script only sets the labels.
        let medals = this.pMedals != null ? <i32>this.pMedals!.value : 0;
        let t = this.pResultsT != null ? this.pResultsT!.value : 0;
        let names = ["finished", "90% clean", "full chorus"];
        for (let i = 0; i < 3; i++) {
            let strike = t > 0.15 + <f64>i * 0.3;
            let earned = (medals & (1 << i)) != 0;
            let mx = cx + (<f64>i - 1) * 110;
            let my = top + (compact ? 186 : 230);
            if (strike) {
                this.medalLabels[i].clear();
                this.medalLabels[i].append(names[i], this.capStyle!);
                this.drawAt(renderer, this.medalLabels[i], mx, my + 30, true);
            }
        }

        let bw = Math.min(w * 0.29, 140);
        let gap = 8;
        let x0 = cx - (bw * 3 + gap * 2) * 0.5;
        let by = Math.min(h * 0.78, h - 58);
        this.drawButton(renderer, BTN_AGAIN, x0, by, bw, 46, "again", true, alpha, live);
        this.drawButton(renderer, BTN_ENCORE, x0 + bw + gap, by, bw, 46, "encore", true, alpha, live);
        this.drawButton(renderer, BTN_LEVELS, x0 + (bw + gap) * 2, by, bw, 46, "levels", true, alpha, live);
    }
}
