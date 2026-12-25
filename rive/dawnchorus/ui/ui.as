// The screens (contract 3.4): title, levels, how-to, calibrate, ride HUD,
// pause, results. Text is shaped and drawn here so the screens need no bound
// text nodes; everything reads the Core-owned view model and never writes it.
// Hit rectangles for every button go into ui/buttons.as for Core to test.

import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Paint, PaintStyle, StrokeCap } from "rive/paint";
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Vector } from "rive/vector";
import { Path } from "rive/path";
import { PropertyNumber, PropertyBoolean, PropertyString, PropertyEnum } from "rive/data";
import { Font, Text, TextRunStyle } from "rive/text";

import {
    buttons,
    BTN_CRUISE, BTN_RHYTHM, BTN_VIRTUOSO, BTN_HOWTO, BTN_SYNC,
    BTN_SKIP, BTN_MINUS, BTN_PLUS, BTN_DONE,
    BTN_PAUSE, BTN_RESUME, BTN_RESTART, BTN_QUIT, BTN_AGAIN, BTN_LEVELS,
    BTN_ROUTE1, BTN_ROUTE2, BTN_ROUTE3, BTN_ROUTE4, BTN_ROUTE5, BTN_DAILY, BTN_ENCORE,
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
    pLevel: PropertyNumber? = null;
    pGroove: PropertyNumber? = null;
    pTiming: PropertyString? = null;
    pHitSeq: PropertyNumber? = null;
    pSprinting: PropertyBoolean? = null;
    pSprintCharge: PropertyNumber? = null;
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
    // Virtuoso touch targets: a stroke paint recoloured per lane (lane
    // colours match the board's note hoops) and the label paint.
    touchEdge: Paint = new Paint();
    touchLabelPaint: Paint = new Paint();

    title: Text = new Text();
    eyebrow: Text = new Text();
    sub: Text = new Text();
    level: Text = new Text();
    getReady: Text = new Text();
    score: Text = new Text();
    streak: Text = new Text();
    acc: Text = new Text();
    mult: Text = new Text();
    grooveCap: Text = new Text();
    timing: Text = new Text();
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
    pausedSubFallback: Text = new Text();
    medalLabels: Array<Text> = [new Text(), new Text(), new Text()];
    caps: Array<Text> = [new Text(), new Text(), new Text()];
    // Virtuoso touch targets: one numbered label per lane, shaped once.
    touchLabels: Array<Text> = [new Text(), new Text(), new Text(), new Text()];
    routeCaps: Array<Text> = [];
    routeDetails: Array<Text> = [];
    lastSongName: string = "";
    lastSongInfo: string = "";
    resultsSub: Text = new Text();

    // One shaped label per button id.
    btnLabels: StaticArray<Text> = new StaticArray<Text>(64);

    titleStyle: TextRunStyle? = null;
    eyebrowStyle: TextRunStyle? = null;
    subStyle: TextRunStyle? = null;
    levelStyle: TextRunStyle? = null;
    readyStyle: TextRunStyle? = null;
    scoreStyle: TextRunStyle? = null;
    smallStyle: TextRunStyle? = null;
    accStyle: TextRunStyle? = null;
    multStyle: TextRunStyle? = null;
    timingStyle: TextRunStyle? = null;
    doneStyle: TextRunStyle? = null;
    doneScoreStyle: TextRunStyle? = null;
    doneAccStyle: TextRunStyle? = null;
    lineStyle: TextRunStyle? = null;
    btnStyle: TextRunStyle? = null;
    capStyle: TextRunStyle? = null;
    bigValueStyle: TextRunStyle? = null;
    cardStyle: TextRunStyle? = null;
    touchStyle: TextRunStyle? = null;

    lastScore: string = "";
    lastStreak: string = "";
    lastAcc: string = "";
    lastMult: string = "";
    lastTiming: string = "";
    sprintLabel: Text = new Text();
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
            this.pLevel = vm.getNumber("level");
            this.pGroove = vm.getNumber("groove");
            this.pTiming = vm.getString("timing");
            this.pHitSeq = vm.getNumber("hitSeq");
            this.pSprinting = vm.getBoolean("sprinting");
            this.pSprintCharge = vm.getNumber("sprintCharge");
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
        this.touchEdge.style = PaintStyle.stroke;
        this.touchEdge.thickness = 2;
        this.touchLabelPaint.style = PaintStyle.fill;

        let font = context.font("Inter");
        if (font == null) {
            context.log("ui: Inter font missing");
            return false;
        }
        this.font = font;

        this.titleStyle = this.style(40, this.pale, 5);
        this.eyebrowStyle = this.style(12, this.dim, 4.2);
        this.subStyle = this.style(15, this.dim, 0.4);
        this.levelStyle = this.style(12, this.faint, 1.6);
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
        this.bigValueStyle = this.style(30, this.accent, 0.5);
        this.cardStyle = this.style(11, this.pale, 0.8);
        this.touchStyle = this.style(17, this.touchLabelPaint, 1);

        for (let i = 0; i < 64; i++) {
            this.btnLabels[i] = new Text();
        }
        for (let i = 0; i < 5; i++) {
            this.routeCaps.push(new Text());
            this.routeDetails.push(new Text());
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

    override advance(seconds: f64): bool {
        this.frameSeconds = seconds;
        this.clock += seconds;
        this.scorePop += seconds;
        this.timingAge += seconds;
        this.sprintAge += seconds;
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
        let ox = (centered ? x - w * 0.5 : x) - bounds.v0.x;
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
        if (prev != "none" && fade < 1) {
            this.drawScreen(renderer, this.screenIndex(prev), 1 - fade * 0.5, false);
        }
        let ease = 1 - (1 - fade) * (1 - fade); // ease-out
        this.drawScreen(renderer, this.screenIndex(screen), ease, true);
    }

    drawScreen(renderer: Renderer, screen: i32, alpha: f64, live: bool): void {
        if (screen == 0) {
            this.drawTitle(renderer, alpha);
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
        this.btnFill.color = enabled
            ? Color.rgba(30, 22, 52, <i32>(200 * alpha))
            : Color.rgba(18, 15, 32, <i32>(160 * alpha));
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
            if (this.btnLabels[id].isEmpty) {
                this.btnLabels[id].append(label, this.btnStyle!);
            }
            this.pale.color = Color.rgba(255, 232, 198, <i32>((enabled ? 235 : 90) * alpha));
            this.drawAt(renderer, this.btnLabels[id], x + w * 0.5, y + h * labelFrac - 9, true);
        }
    }

    drawTitle(renderer: Renderer, alpha: f64): void {
        let w = this.width;
        let h = this.height;
        let cx = w * 0.5;
        let top = h * 0.235;
        // The wordmark is hand-drawn art now: the Lettering Node in scene.rml
        // (bound to artTitle), so the script no longer sets the title text.
        let cover = this.pCover != null && this.pCover!.value > 0.5;
        if (!cover) {
            // SpinChain eyebrow above the hand-drawn wordmark: the game is a
            // SpinChain experiment, and the Realm title reads
            // "SpinChain - Dawn Chorus".
            if (this.eyebrow.isEmpty) {
                this.eyebrow.append("SPINCHAIN", this.eyebrowStyle!);
            }
            this.dim.color = Color.rgba(255, 232, 198, <i32>(175 * alpha));
            this.drawAt(renderer, this.eyebrow, cx, top - 66, true);
            if (this.sub.isEmpty) {
                this.sub.append("press anywhere to begin", this.subStyle!);
            }
            let breathe = 0.68 + 0.32 * (0.5 + 0.5 * Math.sin(this.clock * 2.4));
            this.dim.color = Color.rgba(255, 232, 198, <i32>(158 * breathe * alpha));
            this.drawAt(renderer, this.sub, cx, top + 58, true);

            if (this.level.isEmpty) {
                this.level.append("SOUND ON", this.levelStyle!);
            }
            this.faint.color = Color.rgba(255, 232, 198, <i32>(84 * alpha));
            this.drawAt(renderer, this.level, cx, top + 86, true);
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
        let top = h * 0.14;

        let route = this.pRouteId != null ? <i32>this.pRouteId!.value : 1;
        let title = this.routeInfo(route - 1, 0);
        if (title.length == 0) {
            title = "First Light";
        }
        let upper = title.toUpperCase();
        this.lastSongName = this.set(this.songName, upper, this.lastSongName, this.titleStyle!);
        this.pale.color = Color.rgba(255, 232, 198, <i32>(255 * alpha));
        this.drawAt(renderer, this.songName, cx, top, true);
        let infoText = "route " + (<i64>route).toString() + " · " + this.routeInfo(route - 1, 2)
            + " · " + this.routeInfo(route - 1, 1) + " bpm";
        this.lastSongInfo = this.set(this.songInfo, infoText, this.lastSongInfo, this.subStyle!);
        this.dim.color = Color.rgba(255, 232, 198, <i32>(158 * alpha));
        this.drawAt(renderer, this.songInfo, cx, top + 52, true);

        let unlock2 = this.pUnlocked2 != null && this.pUnlocked2!.value > 0.5;
        let unlock3 = this.pUnlocked3 != null && this.pUnlocked3!.value > 0.5;
        let unlock4 = this.pUnlocked4 != null && this.pUnlocked4!.value > 0.5;
        let unlock5 = this.pUnlocked5 != null && this.pUnlocked5!.value > 0.5;
        let cardW = Math.min(w * 0.82, 480);
        let left = cx - cardW * 0.5;
        let cardsY = Math.max(h * 0.24, h * 0.14 + 64);
        let routeH = Math.max(40, Math.min(62, h * 0.075));
        let routeGap = Math.min(10, cardW * 0.03);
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
            let textAlpha = open ? (picked ? 235 : 150) : 60;
            this.pale.color = Color.rgba(255, 232, 198, <i32>(textAlpha * alpha));
            this.drawAt(renderer, this.routeCaps[i], x + routeW * 0.5, cardsY + routeH * 0.30, true);
            let detail = open
                ? this.routeInfo(i, 1) + " · " + this.routeInfo(i, 2)
                : "finish route " + (<i64>i).toString();
            if (this.routeDetails[i].isEmpty && detail.length > 0) {
                this.routeDetails[i].append(detail, this.capStyle!);
            }
            this.faint.color = Color.rgba(255, 232, 198, <i32>((open ? 150 : 90) * alpha));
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
            let textAlpha = open ? (picked ? 235 : 150) : 60;
            this.pale.color = Color.rgba(255, 232, 198, <i32>(textAlpha * alpha));
            this.drawAt(renderer, this.routeCaps[idx], x + w2 * 0.5, row2Y + routeH * 0.30, true);
            let detail = open
                ? this.routeInfo(idx, 1) + " · " + this.routeInfo(idx, 2)
                : "finish route " + (<i64>idx).toString();
            if (this.routeDetails[idx].isEmpty && detail.length > 0) {
                this.routeDetails[idx].append(detail, this.capStyle!);
            }
            this.faint.color = Color.rgba(255, 232, 198, <i32>((open ? 150 : 90) * alpha));
            this.drawAt(renderer, this.routeDetails[idx], x + w2 * 0.5, row2Y + routeH * 0.56, true);
        }

        let y = cardsY + routeH * 2 + routeGap + Math.min(14, h * 0.02) * 1.5;
        let rowH = Math.max(42, Math.min(64, h * 0.088));
        let gap = Math.min(14, h * 0.02);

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
            this.faint.color = Color.rgba(255, 232, 198, <i32>(110 * alpha));
            this.drawAt(renderer, this.caps[i], left + 18, y + rowH * 0.62, false);
            // best medals this visit on the right of the button
            let prop = bestProps[i];
            let medals = prop != null ? <i32>prop!.value : 0;
            this.drawMedalRow(renderer, left + cardW - 78, y + rowH * 0.5, medals, alpha);
            y += rowH + gap;
        }

        let sy = Math.min(y + 8, h - 54);
        let third = cardW / 3;
        let dailyOn = this.pDailyOn != null && this.pDailyOn!.value > 0.5;
        this.drawButton(renderer, BTN_HOWTO, left, sy, third, 40, "how to play", true, alpha, live);
        this.drawButton(renderer, BTN_DAILY, left + third, sy, third, 40,
            dailyOn ? "daily · on" : "daily", true, alpha, live);
        this.drawButton(renderer, BTN_SYNC, left + third * 2, sy, cardW - third * 2, 40,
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
        let by = h * 0.87;
        this.drawButton(renderer, BTN_MINUS, cx - bw - 70, by, bw, 40, "− earlier", true, alpha, live);
        this.drawButton(renderer, BTN_PLUS, cx + 70, by, bw, 40, "+ later", true, alpha, live);
        this.drawButton(renderer, BTN_DONE, cx - 40, by + 52, 80, 40, "done", true, alpha, live);
    }

    drawRide(renderer: Renderer, alpha: f64, live: bool): void {
        let w = this.width;
        let h = this.height;
        let seconds = this.pSeconds != null ? this.pSeconds!.value : 0;
        if (seconds < 0) {
            this.drawCountIn(renderer, w, h, seconds, alpha);
        } else {
            this.drawStats(renderer, w, h, alpha);
        }
        // Virtuoso pointer play gets its thumb targets, drawn before the
        // timing word so a near-miss label stays readable over them. The
        // groove meter sits in the same bottom-left thumb corner, so it
        // yields to the targets in this mode only (the strike-ring arc in
        // the world still shows the groove).
        let touch = this.virtuosoTouchActive();
        if (touch) {
            this.drawVirtuosoTouch(renderer, w, h, alpha);
        } else {
            this.drawGroove(renderer, h, alpha);
        }
        this.drawTiming(renderer, w, h, alpha);
        // Small pause button, top centre, outside the lane corridor.
        this.drawPauseButton(renderer, w, alpha, live);
    }

    // Touch/pointer Virtuoso: level 2 with hintMode 0 (pointer seen, no
    // keyboard or gamepad yet — the same mode that hides the board's key
    // caps in world3d drawHints). Keyboard and gamepad rides keep their
    // board hints and get no targets.
    virtuosoTouchActive(): bool {
        let level = this.pLevel != null ? this.pLevel!.value : 1;
        let mode = this.pHintMode != null ? <i32>this.pHintMode!.value : 1;
        return level >= 2 && mode == 0;
    }

    // Four thumb targets for a level-2 pointer ride.
    //
    // Placement vs Contract 5 (no HUD element may cross the lane corridor):
    // the row sits entirely below the strike line (0.80h). Notes travel
    // only from the horizon (0.40h) to the strike line, so nothing here
    // crosses the corridor the notes ride in — the same below-the-ring
    // strip where the world already draws its key-cap hints and the HUD
    // already draws the timing word. Each pill is centred on its lane
    // centre as the board projects it at the pill row's height, using the
    // board's own projection (world3d.as laneXAt/halfWidthExt: nearHalf
    // 0.448w for four lanes, widening by 1.18x from the strike line to the
    // bottom edge, lane units -0.75/-0.25/+0.25/+0.75). At this height the
    // projected centres land within a few px of the quarter-zone centres
    // Core actually judges (lane = floor(x / width * 4)), and every pill
    // lies inside its own quarter, so a finger aimed at a pill is judged
    // as that lane. Pill colours are the board's per-lane note colours.
    //
    // The pills are deliberately NOT pushed into the buttons list: Core
    // hit-tests buttons before lane zones, so registering them would
    // swallow the very presses they advertise (the pause button is the
    // only registered ride control, top centre).
    drawVirtuosoTouch(renderer: Renderer, w: f64, h: f64, alpha: f64): void {
        let cx = w * 0.5;
        let strikeY = h * 0.8;
        let nearHalf = w * 0.448;
        let rowH = Math.max(30, Math.min(58, h * 0.11));
        let cy = strikeY + (h - strikeY) * 0.6;
        let top = cy - rowH * 0.5;
        let k = clamp01((cy - strikeY) / Math.max(1, h - strikeY));
        let half = nearHalf * (1 + 0.18 * k);
        let spacing = half * 0.5;
        let pillW = Math.min(spacing - 10, 190);
        if (pillW < 44) {
            pillW = Math.min(44, w);
        }
        let reds = [120, 140, 255, 255];
        let greens = [196, 232, 198, 148];
        let blues = [240, 205, 120, 128];
        let words = ["1", "2", "3", "4"];
        for (let lane = 0; lane < 4; lane++) {
            let unit = (<f64>lane - 1.5) * 0.5;
            let laneX = cx + unit * half;
            let x = laneX - pillW * 0.5;
            if (x < 4) {
                x = 4;
            }
            if (x + pillW > w - 4) {
                x = w - 4 - pillW;
            }
            this.rect.reset();
            roundRect(this.rect, x, top, pillW, rowH, Math.min(14, rowH * 0.4));
            this.btnFill.color = Color.rgba(24, 18, 40, <i32>(185 * alpha));
            renderer.drawPath(this.rect, this.btnFill);
            this.touchEdge.color = Color.rgba(reds[lane], greens[lane], blues[lane], <i32>(210 * alpha));
            renderer.drawPath(this.rect, this.touchEdge);
            if (this.touchLabels[lane].isEmpty) {
                this.touchLabels[lane].append(words[lane], this.touchStyle!);
            }
            this.touchLabelPaint.color = Color.rgba(reds[lane], greens[lane], blues[lane], <i32>(235 * alpha));
            this.drawAt(renderer, this.touchLabels[lane], laneX, cy - 8, true);
        }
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
        this.pauseShape.moveTo(point(x + 12, y + 9));
        this.pauseShape.lineTo(point(x + 12, y + 21));
        this.pauseShape.moveTo(point(x + 22, y + 9));
        this.pauseShape.lineTo(point(x + 22, y + 21));
        this.dim.color = Color.rgba(255, 232, 198, <i32>(150 * alpha));
        this.dim.style = PaintStyle.stroke;
        this.dim.thickness = 2.4;
        this.dim.cap = StrokeCap.round;
        renderer.drawPath(this.pauseShape, this.dim);
        this.dim.style = PaintStyle.fill;
    }

    drawCountIn(renderer: Renderer, w: f64, h: f64, seconds: f64, alpha: f64): void {
        let cx = w * 0.5;
        let y = h * 0.415;
        if (this.getReady.isEmpty) {
            this.getReady.append("GET READY", this.readyStyle!);
        }
        this.accent.color = Color.rgba(255, 190, 120, <i32>(255 * alpha));
        this.drawAt(renderer, this.getReady, cx, y, true);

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
            path.moveTo(point(x - 2.4, y + 30));
            path.lineTo(point(x + 2.4, y + 30));
            path.lineTo(point(x + 2.4, y + 42));
            path.lineTo(point(x - 2.4, y + 42));
            path.close();
        }
        this.faint.color = Color.rgba(255, 232, 198, <i32>(80 * alpha));
        renderer.drawPath(this.tickDim, this.faint);
        this.accent.color = Color.rgba(255, 190, 120, <i32>(230 * alpha));
        renderer.drawPath(this.tickLit, this.accent);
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

        // Sprint: a ring burst at the entry, then a pulsing badge under the
        // multiplier while it lasts.
        let sprinting = this.pSprinting != null && this.pSprinting!.value;
        if (sprinting != this.sprintingSeen) {
            if (sprinting) {
                this.sprintAge = 0;
            }
            this.sprintingSeen = sprinting;
        }
        if (sprinting) {
            let pulse = 0.5 + 0.5 * Math.sin(this.clock * 14);
            this.accent.color = Color.rgba(255, 208, 150, <i32>((170 + pulse * 70) * alpha));
            if (this.sprintLabel.isEmpty) {
                this.sprintLabel.append("SPRINT ×2", this.capStyle!);
            }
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
        let cy = h * 0.225;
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

    // The groove meter: a line that fills with the share of the pulse the
    // rider is keeping. The ring in the world reads the same value.
    drawGroove(renderer: Renderer, h: f64, alpha: f64): void {
        let groove = this.pGroove != null ? clamp01(this.pGroove!.value) : 0.3;
        if (this.grooveCap.isEmpty) {
            this.grooveCap.append("GROOVE", this.capStyle!);
        }
        let x = 22;
        let y = h - 26;
        let bw = 88;
        this.faint.color = Color.rgba(255, 232, 198, <i32>(100 * alpha));
        this.drawAt(renderer, this.grooveCap, x, y - 18, false);

        this.progressShape.reset();
        this.progressShape.moveTo(point(x, y));
        this.progressShape.lineTo(point(x + bw, y));
        this.faint.color = Color.rgba(255, 232, 198, <i32>(60 * alpha));
        this.faint.style = PaintStyle.stroke;
        this.faint.thickness = 3.2;
        this.faint.cap = StrokeCap.round;
        renderer.drawPath(this.progressShape, this.faint);
        if (groove > 0.01) {
            this.progressShape.reset();
            this.progressShape.moveTo(point(x, y));
            this.progressShape.lineTo(point(x + bw * groove, y));
            this.accent.color = Color.rgba(255, 196, 130, <i32>((70 + 185 * groove) * alpha));
            this.accent.style = PaintStyle.stroke;
            this.accent.thickness = 3.2;
            this.accent.cap = StrokeCap.round;
            renderer.drawPath(this.progressShape, this.accent);
        }
        this.faint.style = PaintStyle.fill;
        this.accent.style = PaintStyle.fill;
    }

    // Near-misses say which way they went, just under the ring.
    drawTiming(renderer: Renderer, w: f64, h: f64, alpha: f64): void {
        let text = this.pTiming != null ? this.pTiming!.value : "";
        if (text == "") {
            this.lastTiming = "";
            return;
        }
        if (text != this.lastTimingText) {
            this.timingAge = 0;
            this.lastTimingText = text;
        }
        let spring = this.timingAge < 0.14 ? 1 + 0.28 * (1 - this.timingAge / 0.14) : 1;
        let fade = this.timingAge < 0.5 ? 1 : Math.max(0.35, 1 - (this.timingAge - 0.5) * 1.6);
        this.accent.color = Color.rgba(255, 208, 150, <i32>(225 * alpha * fade));
        this.lastTiming = this.set(this.timing, text, this.lastTiming, this.timingStyle!);
        this.drawAtScale(renderer, this.timing, w * 0.5, h * 0.8 + 42, true, spring);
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
        if (this.pausedLabel.isEmpty) {
            this.pausedLabel.append("PAUSED", this.doneStyle!);
            this.pausedSub.append("resume counts you back in", this.capStyle!);
            this.pausedSubFallback.append("resume gives you a second", this.capStyle!);
        }
        this.drawAt(renderer, this.pausedLabel, cx, top, true);
        this.faint.color = Color.rgba(255, 232, 198, <i32>(110 * alpha));
        let fallback = this.pClockState != null && this.pClockState!.value == 2;
        this.drawAt(renderer, fallback ? this.pausedSubFallback : this.pausedSub, cx, top + 40, true);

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
        let top = h * 0.22;
        this.pale.color = Color.rgba(255, 232, 198, <i32>(255 * alpha));
        this.accent.color = Color.rgba(255, 190, 120, <i32>(255 * alpha));
        this.dim.color = Color.rgba(255, 232, 198, <i32>(158 * alpha));
        if (this.done.isEmpty) {
            this.done.append("RIDE COMPLETE", this.doneStyle!);
        }
        this.drawAt(renderer, this.done, cx, top, true);

        // Score and accuracy count up over the first 0.6 s of the results.
        let rt = this.pResultsT != null ? this.pResultsT!.value : 0;
        let up = clamp01(rt / 0.6);
        let easeUp = 1 - (1 - up) * (1 - up) * (1 - up);
        let scoreFull = this.pScore != null ? <i64>this.pScore!.value : 0;
        let score = <i64>Math.round(<f64>scoreFull * easeUp);
        this.lastDoneScore = this.set(this.doneScore, score.toString(), this.lastDoneScore, this.doneScoreStyle!);
        this.drawAt(renderer, this.doneScore, cx, top + 48, true);

        let accFull = this.pAcc != null ? this.pAcc!.value : 0;
        let acc = accFull * easeUp;
        let pct = Math.round(acc * 1000) / 10;
        this.lastDoneAcc = this.set(this.doneAcc, pct.toString() + "% accuracy", this.lastDoneAcc, this.doneAccStyle!);
        this.drawAt(renderer, this.doneAcc, cx, top + 116, true);

        let line = this.pResult != null ? this.pResult!.value : "";
        this.faint.color = Color.rgba(255, 232, 198, <i32>(110 * alpha));
        if (line != "") {
            this.lastResult = this.set(this.doneLine, line, this.lastResult, this.lineStyle!);
            this.drawAt(renderer, this.doneLine, cx, top + 146, true);
        }

        // The chorus row: who was awake at the end, in musician order.
        let total = this.pChorusTotal != null ? <i32>this.pChorusTotal!.value : 0;
        if (total > 0) {
            let gap = 30;
            let left = cx - (total - 1) * gap * 0.5;
            let ry = top + 172;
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
            let my = top + 230;
            if (strike) {
                this.medalLabels[i].clear();
                this.medalLabels[i].append(names[i], this.capStyle!);
                this.drawAt(renderer, this.medalLabels[i], mx, my + 30, true);
            }
        }

        let bw = Math.min(w * 0.29, 140);
        let gap = 8;
        let x0 = cx - (bw * 3 + gap * 2) * 0.5;
        let by = h * 0.78;
        this.drawButton(renderer, BTN_AGAIN, x0, by, bw, 46, "again", true, alpha, live);
        this.drawButton(renderer, BTN_ENCORE, x0 + bw + gap, by, bw, 46, "encore", true, alpha, live);
        this.drawButton(renderer, BTN_LEVELS, x0 + (bw + gap) * 2, by, bw, 46, "levels", true, alpha, live);
    }
}
