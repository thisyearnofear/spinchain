// The HUD (contract 3, section UI): title, count-in, score/accuracy over the
// ride, results. Text is shaped and drawn here so the screens need no bound
// text nodes; everything reads the Core-owned view model and never writes it.

import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Paint, PaintStyle } from "rive/paint";
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { Vector } from "rive/vector";
import { Path } from "rive/path";
import { PropertyNumber, PropertyBoolean, PropertyString } from "rive/data";
import { Font, Text, TextRunStyle } from "rive/text";

function clamp01(v: f64): f64 {
    return Math.max(0, Math.min(1, v));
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
    pBeat: PropertyNumber? = null;
    pLevel: PropertyNumber? = null;
    pClock: PropertyNumber? = null;
    pResult: PropertyString? = null;

    font: Font? = null;
    pale: Paint = new Paint();
    dim: Paint = new Paint();
    faint: Paint = new Paint();
    accent: Paint = new Paint();
    panel: Paint = new Paint();

    title: Text = new Text();
    sub: Text = new Text();
    level: Text = new Text();
    getReady: Text = new Text();
    score: Text = new Text();
    streak: Text = new Text();
    acc: Text = new Text();
    mult: Text = new Text();
    clock: Text = new Text();
    done: Text = new Text();
    doneScore: Text = new Text();
    doneAcc: Text = new Text();
    doneLine: Text = new Text();

    titleStyle: TextRunStyle? = null;
    subStyle: TextRunStyle? = null;
    levelStyle: TextRunStyle? = null;
    readyStyle: TextRunStyle? = null;
    scoreStyle: TextRunStyle? = null;
    smallStyle: TextRunStyle? = null;
    accStyle: TextRunStyle? = null;
    multStyle: TextRunStyle? = null;
    clockStyle: TextRunStyle? = null;
    doneStyle: TextRunStyle? = null;
    doneScoreStyle: TextRunStyle? = null;
    doneAccStyle: TextRunStyle? = null;
    lineStyle: TextRunStyle? = null;

    lastScore: string = "";
    lastStreak: string = "";
    lastAcc: string = "";
    lastMult: string = "";
    lastClock: string = "";
    lastDoneScore: string = "";
    lastDoneAcc: string = "";
    lastResult: string = "";

    dotShape: Path = new Path();
    tickLit: Path = new Path();
    tickDim: Path = new Path();
    scrimShape: Path = new Path();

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
            this.pBeat = vm.getNumber("beatPhase");
            this.pLevel = vm.getNumber("level");
            this.pClock = vm.getNumber("clockState");
            this.pResult = vm.getString("resultLine");
        }

        this.pale.style = PaintStyle.fill;
        this.pale.color = Color.rgba(255, 232, 198, 255);
        this.dim.style = PaintStyle.fill;
        this.dim.color = Color.rgba(255, 232, 198, 158);
        this.faint.style = PaintStyle.fill;
        this.faint.color = Color.rgba(255, 232, 198, 84);
        this.accent.style = PaintStyle.fill;
        this.accent.color = Color.rgba(255, 190, 120, 255);
        this.panel.style = PaintStyle.fill;
        this.panel.color = Color.rgba(12, 9, 24, 168);

        let font = context.font("Inter");
        if (font == null) {
            context.log("ui: Inter font missing");
            return false;
        }
        this.font = font;

        this.titleStyle = this.style(40, this.pale, 5);
        this.subStyle = this.style(15, this.dim, 0.4);
        this.levelStyle = this.style(12, this.faint, 1.6);
        this.readyStyle = this.style(17, this.accent, 3);
        this.scoreStyle = this.style(30, this.pale, 0.5);
        this.smallStyle = this.style(12, this.dim, 0.6);
        this.accStyle = this.style(22, this.pale, 0.3);
        this.multStyle = this.style(13, this.accent, 0.4);
        this.clockStyle = this.style(10, this.dim, 0.8);
        this.doneStyle = this.style(26, this.pale, 4);
        this.doneScoreStyle = this.style(52, this.accent, 0.5);
        this.doneAccStyle = this.style(17, this.pale, 0.3);
        this.lineStyle = this.style(12, this.faint, 0.2);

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

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
        this.ready = true;
    }

    // Rebuild a shaped run only when its string changes; shaping every label
    // every frame would cost far more than drawing them.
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

    override draw(renderer: Renderer): void {
        if (!this.ready || this.font == null) {
            return;
        }
        let started = this.pStarted != null && this.pStarted!.value;
        let finished = this.pFinished != null && this.pFinished!.value;
        if (finished) {
            this.drawResults(renderer, this.width, this.height);
        } else if (!started) {
            this.drawTitle(renderer, this.width, this.height);
        } else {
            this.drawRide(renderer, this.width, this.height);
        }
    }

    drawTitle(renderer: Renderer, w: f64, h: f64): void {
        let cx = w * 0.5;
        let top = h * 0.235;
        if (this.title.isEmpty) {
            this.title.append("DAWN CHORUS", this.titleStyle!);
        }
        this.drawAt(renderer, this.title, cx, top, true);

        if (this.sub.isEmpty) {
            this.sub.append("tap anywhere to begin", this.subStyle!);
        }
        this.drawAt(renderer, this.sub, cx, top + 58, true);

        if (this.level.isEmpty) {
            let level = this.pLevel != null ? <i32>this.pLevel!.value : 1;
            let name = level <= 0 ? "cruise" : (level == 1 ? "rhythm" : "virtuoso");
            this.level.append(name.toUpperCase() + "  ·  SOUND ON", this.levelStyle!);
        }
        this.drawAt(renderer, this.level, cx, top + 86, true);
    }

    drawRide(renderer: Renderer, w: f64, h: f64): void {
        let seconds = this.pSeconds != null ? this.pSeconds!.value : 0;
        if (seconds < 0) {
            this.drawCountIn(renderer, w, h, seconds);
        } else {
            this.drawStats(renderer, w, h);
        }
        this.drawClockTag(renderer, w, h);
    }

    drawCountIn(renderer: Renderer, w: f64, h: f64, seconds: f64): void {
        let cx = w * 0.5;
        let y = h * 0.415;
        if (this.getReady.isEmpty) {
            this.getReady.append("GET READY", this.readyStyle!);
        }
        this.drawAt(renderer, this.getReady, cx, y, true);

        // Eight ticks, two bars: one lights per count so the player can
        // start riding on the downbeat.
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
            path.moveTo(this.point(x - 2.4, y + 30));
            path.lineTo(this.point(x + 2.4, y + 30));
            path.lineTo(this.point(x + 2.4, y + 42));
            path.lineTo(this.point(x - 2.4, y + 42));
            path.close();
        }
        this.faint.color = Color.rgba(255, 232, 198, 80);
        renderer.drawPath(this.tickDim, this.faint);
        this.accent.color = Color.rgba(255, 190, 120, 230);
        renderer.drawPath(this.tickLit, this.accent);
    }

    drawStats(renderer: Renderer, w: f64, h: f64): void {
        let score = this.pScore != null ? <i64>this.pScore!.value : 0;
        let streak = this.pStreak != null ? <i32>this.pStreak!.value : 0;
        let mult = this.pMult != null ? this.pMult!.value : 1;
        let acc = this.pAcc != null ? this.pAcc!.value : 1;
        let top = h * 0.072;

        this.lastScore = this.set(this.score, score.toString(), this.lastScore, this.scoreStyle!);
        this.drawAt(renderer, this.score, 24, top, false);

        if (streak > 0) {
            this.lastStreak = this.set(this.streak, (<i64>streak).toString() + " STREAK", this.lastStreak, this.smallStyle!);
            this.drawAt(renderer, this.streak, 26, top + 36, false);
        }

        let pct = Math.round(acc * 1000) / 10;
        this.lastAcc = this.set(this.acc, pct.toString() + "%", this.lastAcc, this.accStyle!);
        this.drawRight(renderer, this.acc, w - 24, top + 4);

        let m = Math.round(mult * 10) / 10;
        this.lastMult = this.set(this.mult, "×" + m.toString(), this.lastMult, this.multStyle!);
        this.drawRight(renderer, this.mult, w - 24, top + 34);

        this.drawBeatDots(renderer, w, h);
    }

    drawBeatDots(renderer: Renderer, w: f64, h: f64): void {
        let phase = this.pBeat != null ? clamp01(this.pBeat!.value) : 0;
        let pulse = 1 - phase;
        let size = 2.2 + pulse * 2.2;
        let y = h * 0.165;
        let cx = w * 0.5;
        this.dotShape.reset();
        for (let i = -1; i <= 2; i++) {
            let x = cx + <f64>i * 16;
            this.dotShape.moveTo(this.point(x + size, y));
            this.dotShape.cubicTo(this.point(x + size, y + size), this.point(x + size * 0.55, y + size), this.point(x, y + size));
            this.dotShape.cubicTo(this.point(x - size * 0.55, y + size), this.point(x - size, y + size), this.point(x - size, y));
            this.dotShape.cubicTo(this.point(x - size, y - size), this.point(x - size * 0.55, y - size), this.point(x, y - size));
            this.dotShape.cubicTo(this.point(x + size * 0.55, y - size), this.point(x + size, y - size), this.point(x + size, y));
            this.dotShape.close();
        }
        this.accent.color = Color.rgba(255, 190, 120, 60 + <i32>(pulse * 120));
        renderer.drawPath(this.dotShape, this.accent);
    }

    drawClockTag(renderer: Renderer, w: f64, h: f64): void {
        let state = this.pClock != null ? <i32>this.pClock!.value : 0;
        let text = state == 2 ? "frame clock" : (state == 1 ? "audio clock" : "");
        if (text == "") {
            return;
        }
        this.lastClock = this.set(this.clock, text, this.lastClock, this.clockStyle!);
        this.drawAt(renderer, this.clock, 22, h - 22, false);
    }

    drawResults(renderer: Renderer, w: f64, h: f64): void {
        this.scrimShape.reset();
        this.scrimShape.moveTo(this.point(0, 0));
        this.scrimShape.lineTo(this.point(w, 0));
        this.scrimShape.lineTo(this.point(w, h));
        this.scrimShape.lineTo(this.point(0, h));
        this.scrimShape.close();
        this.panel.color = Color.rgba(12, 9, 24, 150);
        renderer.drawPath(this.scrimShape, this.panel);

        let cx = w * 0.5;
        let top = h * 0.30;
        if (this.done.isEmpty) {
            this.done.append("RIDE COMPLETE", this.doneStyle!);
        }
        this.drawAt(renderer, this.done, cx, top, true);

        let score = this.pScore != null ? <i64>this.pScore!.value : 0;
        this.lastDoneScore = this.set(this.doneScore, score.toString(), this.lastDoneScore, this.doneScoreStyle!);
        this.drawAt(renderer, this.doneScore, cx, top + 48, true);

        let acc = this.pAcc != null ? this.pAcc!.value : 0;
        let pct = Math.round(acc * 1000) / 10;
        this.lastDoneAcc = this.set(this.doneAcc, pct.toString() + "% accuracy", this.lastDoneAcc, this.doneAccStyle!);
        this.drawAt(renderer, this.doneAcc, cx, top + 116, true);

        let line = this.pResult != null ? this.pResult!.value : "";
        if (line != "") {
            this.lastResult = this.set(this.doneLine, line, this.lastResult, this.lineStyle!);
            this.drawAt(renderer, this.doneLine, cx, top + 146, true);
        }
    }

    point(x: f64, y: f64): Vector {
        return Vector.xy(<f32>x, <f32>y);
    }
}
