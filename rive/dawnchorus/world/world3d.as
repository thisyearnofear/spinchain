// The board (contract 3.5): a lantern-lit road at dawn, two or four lanes, and
// the next 64 notes Core hands over in the shared buffer. Everything is vector
// and drawn over the sky; no post effects, no camera shake.
//
// Tranche 3 part C: the road plays back. Beat and bar lines travel with the
// notes, edge markers scroll with song time, lanes carry distinct colours,
// strikes splat and speak their grade, key caps sit at the ring while the
// player learns, and a waking chorus lights the road's edges.

import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Vector } from "rive/vector";
import { Path } from "rive/path";
import { Paint, PaintStyle, StrokeCap, BlendMode } from "rive/paint";
import { Color } from "rive/color";
import { Mat2D } from "rive/mat2d";
import { PropertyNumber, PropertyBoolean, PropertyEnum } from "rive/data";
import { Font, Text, TextRunStyle } from "rive/text";

import { board, NoteBuffer } from "../core/notes";

const LOOK_TICKS: f64 = 60;
const TICKS_PER_BEAT: f64 = 12;
const FLASH_TIME: f64 = 0.35;
const MISS_TIME: f64 = 0.15;
const HINT_BARS: f64 = 8;

function clamp01(v: f64): f64 {
    return Math.max(0, Math.min(1, v));
}

function point(x: f64, y: f64): Vector {
    return Vector.xy(<f32>x, <f32>y);
}

const CORNER: f64 = 0.5523;

// quadTo wedges on the 1.14.1 renderer while cubic corners (see ellipse)
// are solid, so the corners are drawn as cubics with the kappa control.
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
    let kx = rx * 0.5523;
    let ky = ry * 0.5523;
    path.moveTo(point(cx + rx, cy));
    path.cubicTo(point(cx + rx, cy + ky), point(cx + kx, cy + ry), point(cx, cy + ry));
    path.cubicTo(point(cx - kx, cy + ry), point(cx - rx, cy + ky), point(cx - rx, cy));
    path.cubicTo(point(cx - rx, cy - ky), point(cx - kx, cy - ry), point(cx, cy - ry));
    path.cubicTo(point(cx + kx, cy - ry), point(cx + rx, cy - ky), point(cx + rx, cy));
    path.close();
}

export class World extends Layout {
    ctx: Context? = null;
    width: f64 = 390;
    height: f64 = 844;

    pPhase: PropertyNumber? = null;
    pHitSeq: PropertyNumber? = null;
    pHitLane: PropertyNumber? = null;
    pHitGrade: PropertyNumber? = null;
    pStarted: PropertyBoolean? = null;
    pFinished: PropertyBoolean? = null;
    pSongTicks: PropertyNumber? = null;
    pBar: PropertyNumber? = null;
    pBeatsPerBar: PropertyNumber? = null;
    pLevel: PropertyNumber? = null;
    pHintMode: PropertyNumber? = null;
    pRoute: PropertyNumber? = null;
    route: f64 = 1;
    pSkyOk: PropertyNumber? = null;
    pCover: PropertyNumber? = null;
    pScreen: PropertyEnum? = null;
    pGroove: PropertyNumber? = null;
    riderPath: Path = new Path();
    riderPaint: Paint = new Paint();
    pAwake: Array<PropertyNumber?> = [];

    lastHitSeq: i32 = 0;
    flashLane: i32 = -1;
    flashGrade: i32 = 3;
    flash: f64 = 99;
    beat: f64 = 0;
    ticks: f64 = 0;
    ready: bool = false;

    // Chorus edge lighting: the level only steps when a bar line passes.
    lastBar: i32 = 0;
    edgeTarget: f64 = 0;
    edgeLevel: f64 = 0;

    font: Font? = null;
    gradeText: Text = new Text();
    gradeWord: string = "";
    gradeStyle: TextRunStyle? = null;
    hintStyle: TextRunStyle? = null;
    hintKeys: Array<Text> = [];
    hintPads: Array<Text> = [];
    hintKeyWords: Array<string> = ["D", "F", "J", "K"];
    hintPadWords: Array<string> = ["LB", "LT", "RT", "RB"];
    gradePaint: Paint = new Paint();
    hintPaint: Paint = new Paint();

    roadShape: Path = new Path();
    laneShape: Path = new Path();
    edgeShape: Path = new Path();
    hazeShape: Path = new Path();
    shadeShape: Path = new Path();
    ringShape: Path = new Path();
    ringArc: Path = new Path();
    flashShape: Path = new Path();
    beadShape: Path = new Path();
    beatShape: Path = new Path();
    barShape: Path = new Path();
    markerShape: Path = new Path();
    tuftShape: Path = new Path();
    linkShape: Path = new Path();
    // Notes and ribbons batch per colour slot: 0-1 cool, 2-3 warm.
    noteShapes: Array<Path> = [];
    tailShapes: Array<Path> = [];

    roadPaint: Paint = new Paint();
    shadePaint: Paint = new Paint();
    hazePaint: Paint = new Paint();
    lanePaint: Paint = new Paint();
    edgePaint: Paint = new Paint();
    ringPaint: Paint = new Paint();
    ringGlow: Paint = new Paint();
    groovePaint: Paint = new Paint();
    grooveHalo: Paint = new Paint();
    grooveDot: Paint = new Paint();
    noteRim: Paint = new Paint();
    beadPaint: Paint = new Paint();
    flashPaint: Paint = new Paint();
    splatRingPaint: Paint = new Paint();
    missPaint: Paint = new Paint();
    beatPaint: Paint = new Paint();
    barPaint: Paint = new Paint();
    markerPaint: Paint = new Paint();
    tuftPaint: Paint = new Paint();
    linkPaint: Paint = new Paint();
    notePaints: Array<Paint> = [];
    hoopRims: Array<Paint> = [];
    tailPaints: Array<Paint> = [];

    override init(context: Context): bool {
        this.ctx = context;
        let vm = context.viewModel();
        if (vm != null) {
            this.pPhase = vm.getNumber("beatPhase");
            this.pHitSeq = vm.getNumber("hitSeq");
            this.pHitLane = vm.getNumber("hitLane");
            this.pHitGrade = vm.getNumber("hitGrade");
            this.pStarted = vm.getBoolean("started");
            this.pFinished = vm.getBoolean("finished");
            this.pSongTicks = vm.getNumber("songTicks");
            this.pBar = vm.getNumber("bar");
            this.pBeatsPerBar = vm.getNumber("beatsPerBar");
            this.pLevel = vm.getNumber("level");
            this.pHintMode = vm.getNumber("hintMode");
            this.pRoute = vm.getNumber("routeId");
            this.pSkyOk = vm.getNumber("skyOk");
            this.pCover = vm.getNumber("coverShot");
            this.pScreen = vm.getEnum("screen");
            this.pGroove = vm.getNumber("groove");
            let awakeNames = ["awake0", "awake1", "awake2", "awake3", "awake4", "awake5"];
            for (let i = 0; i < 6; i++) {
                this.pAwake.push(vm.getNumber(awakeNames[i]));
            }
        }

        this.roadPaint.style = PaintStyle.fill;
        this.roadPaint.color = Color.rgba(18, 12, 34, 118);
        this.shadePaint.style = PaintStyle.fill;
        this.shadePaint.color = Color.rgba(8, 6, 18, 112);
        this.shadePaint.feather = 44;
        this.hazePaint.style = PaintStyle.fill;
        this.hazePaint.feather = 60;
        this.hazePaint.color = Color.rgba(244, 177, 131, 24);

        this.lanePaint.style = PaintStyle.stroke;
        this.lanePaint.color = Color.rgba(255, 233, 214, 13);
        this.lanePaint.thickness = 1.2;
        this.edgePaint.style = PaintStyle.stroke;
        this.edgePaint.color = Color.rgba(244, 177, 131, 96);
        this.edgePaint.thickness = 1.6;
        this.edgePaint.cap = StrokeCap.round;

        this.ringPaint.style = PaintStyle.stroke;
        this.ringPaint.color = Color.rgba(255, 217, 160, 210);
        this.ringPaint.thickness = 2.6;
        this.ringPaint.feather = 3;
        this.ringGlow.style = PaintStyle.stroke;
        this.ringGlow.color = Color.rgba(255, 190, 120, 48);
        this.ringGlow.thickness = 12;
        this.groovePaint.style = PaintStyle.stroke;
        this.groovePaint.color = Color.rgba(255, 208, 142, 170);
        this.groovePaint.thickness = 3;
        this.groovePaint.cap = StrokeCap.round;
        this.groovePaint.feather = 2;
        this.grooveHalo.style = PaintStyle.fill;
        this.grooveHalo.color = Color.rgba(255, 200, 120, 60);
        this.grooveDot.style = PaintStyle.fill;
        this.grooveDot.color = Color.rgba(255, 236, 190, 235);
        this.ringGlow.feather = 18;
        this.ringGlow.blendMode = BlendMode.additive;

        // Lane colour slots (two-lane uses slots 0 and 2). Left pair cool,
        // right pair warm; measured L* values are in the tranche-3 report.
        //   slot 0: sky blue    rgb(120, 196, 240)
        //   slot 1: mint        rgb(140, 232, 205)
        //   slot 2: amber       rgb(255, 198, 120)
        //   slot 3: coral       rgb(255, 148, 128)
        // Gates, not gems: hoops of light standing on the road, glassy fill
        // with a bright rim — you ride through them, you don't squash them.
        let fills = [
            Color.rgba(120, 196, 240, 34),
            Color.rgba(140, 232, 205, 34),
            Color.rgba(255, 198, 120, 34),
            Color.rgba(255, 148, 128, 34),
        ];
        let rims = [
            Color.rgba(120, 196, 240, 232),
            Color.rgba(140, 232, 205, 232),
            Color.rgba(255, 198, 120, 232),
            Color.rgba(255, 148, 128, 232),
        ];
        let tails = [
            Color.rgba(120, 196, 240, 72),
            Color.rgba(140, 232, 205, 72),
            Color.rgba(255, 198, 120, 72),
            Color.rgba(255, 148, 128, 72),
        ];
        for (let i = 0; i < 4; i++) {
            this.noteShapes.push(new Path());
            this.tailShapes.push(new Path());
            let np = new Paint();
            np.style = PaintStyle.fill;
            np.color = fills[i];
            np.feather = 1.2;
            this.notePaints.push(np);
            let hp = new Paint();
            hp.style = PaintStyle.stroke;
            hp.color = rims[i];
            hp.thickness = 2.6;
            hp.feather = 0.8;
            this.hoopRims.push(hp);
            let tp = new Paint();
            tp.style = PaintStyle.fill;
            tp.color = tails[i];
            this.tailPaints.push(tp);
        }
        this.noteRim.style = PaintStyle.stroke;
        this.noteRim.color = Color.rgba(255, 244, 224, 200);
        this.noteRim.thickness = 1.4;

        this.beadPaint.style = PaintStyle.fill;
        this.beadPaint.color = Color.rgba(255, 226, 178, 220);
        this.beadPaint.feather = 5;
        this.flashPaint.style = PaintStyle.fill;
        this.flashPaint.blendMode = BlendMode.additive;
        this.splatRingPaint.style = PaintStyle.stroke;
        this.splatRingPaint.blendMode = BlendMode.additive;
        this.splatRingPaint.thickness = 1.6;
        this.missPaint.style = PaintStyle.fill;

        this.beatPaint.style = PaintStyle.fill;
        this.beatPaint.color = Color.rgba(255, 226, 190, 9);
        this.barPaint.style = PaintStyle.fill;
        this.barPaint.color = Color.rgba(255, 226, 190, 34);
        this.markerPaint.style = PaintStyle.fill;
        this.markerPaint.color = Color.rgba(255, 208, 150, 88);
        this.tuftPaint.style = PaintStyle.fill;
        this.tuftPaint.color = Color.rgba(232, 220, 244, 128);
        this.tuftPaint.feather = 5;
        this.linkPaint.style = PaintStyle.fill;
        this.linkPaint.color = Color.rgba(255, 240, 214, 120);

        this.gradePaint.style = PaintStyle.fill;
        this.hintPaint.style = PaintStyle.fill;

        let font = context.font("Inter");
        if (font != null) {
            this.font = font;
            this.gradeStyle = new TextRunStyle(font);
            this.gradeStyle!.size = 13;
            this.gradeStyle!.paint = this.gradePaint;
            this.gradeStyle!.letterSpacing = 2.2;
            this.hintStyle = new TextRunStyle(font);
            this.hintStyle!.size = 12;
            this.hintStyle!.paint = this.hintPaint;
            this.hintStyle!.letterSpacing = 1;
            for (let i = 0; i < 4; i++) {
                let key = new Text();
                key.append(this.hintKeyWords[i], this.hintStyle!);
                this.hintKeys.push(key);
                let pad = new Text();
                pad.append(this.hintPadWords[i], this.hintStyle!);
                this.hintPads.push(pad);
            }
        }

        context.log("dawnchorus world ready");
        return true;
    }

    override resize(width: f64, height: f64, scale: f64): void {
        this.width = width;
        this.height = height;
        this.ready = true;
    }

    override advance(seconds: f64): bool {
        this.beat = this.pPhase != null ? this.pPhase!.value : 0;
        this.ticks = this.pSongTicks != null ? this.pSongTicks!.value : 0;
        this.route = this.pRoute != null ? this.pRoute!.value : 1;
        let seq = this.pHitSeq != null ? <i32>this.pHitSeq!.value : 0;
        if (seq != this.lastHitSeq) {
            this.lastHitSeq = seq;
            this.flashLane = this.pHitLane != null ? <i32>this.pHitLane!.value : -1;
            this.flashGrade = this.pHitGrade != null ? <i32>this.pHitGrade!.value : 3;
            this.flash = 0;
        }
        this.flash += seconds;

        // The chorus lights the road in steps, and only on a bar line.
        let bar = this.pBar != null ? <i32>this.pBar!.value : 0;
        if (bar != this.lastBar) {
            this.lastBar = bar;
            let awake = 0;
            for (let i = 0; i < 6; i++) {
                if (this.pAwake[i] != null && this.pAwake[i]!.value > 0.5) {
                    awake++;
                }
            }
            this.edgeTarget = <f64>awake;
        }
        let chase = this.edgeTarget - this.edgeLevel;
        this.edgeLevel += chase * Math.min(1, seconds * 5);
        return true;
    }

    // Web fallback: no GPU canvas means no mesh rider. A simple rear-view
    // silhouette in the same place keeps the composition: helmet, shoulders,
    // a short cape and the edge-on wheel, wheels touching at 0.93h.
    drawVectorRider(renderer: Renderer, w: f64, h: f64, cx: f64): void {
        let wheelY = h * 0.93;
        let unit = h * 0.115; // wheel contact to helmet top
        let topY = wheelY - unit;
        let shoulderW = unit * 0.52;
        let capeW = unit * 0.62;
        this.riderPath.reset();
        // cape: flares from the shoulders toward mid-thigh
        let shY = topY + unit * 0.30;
        let hemY = topY + unit * 0.72;
        this.riderPath.moveTo(point(cx - shoulderW * 0.5, shY));
        this.riderPath.lineTo(point(cx + shoulderW * 0.5, shY));
        this.riderPath.lineTo(point(cx + capeW * 0.5, hemY));
        this.riderPath.lineTo(point(cx + capeW * 0.18, hemY + unit * 0.05));
        this.riderPath.lineTo(point(cx, hemY - unit * 0.02));
        this.riderPath.lineTo(point(cx - capeW * 0.18, hemY + unit * 0.05));
        this.riderPath.lineTo(point(cx - capeW * 0.5, hemY));
        this.riderPath.close();
        this.riderPaint.style = PaintStyle.fill;
        this.riderPaint.color = Color.rgba(196, 84, 70, 232);
        renderer.drawPath(this.riderPath, this.riderPaint);
        // torso
        this.riderPath.reset();
        this.riderPath.moveTo(point(cx - shoulderW * 0.42, shY + unit * 0.26));
        this.riderPath.lineTo(point(cx - shoulderW * 0.5, shY));
        this.riderPath.lineTo(point(cx + shoulderW * 0.5, shY));
        this.riderPath.lineTo(point(cx + shoulderW * 0.42, shY + unit * 0.26));
        this.riderPath.close();
        this.riderPaint.color = Color.rgba(222, 190, 120, 240);
        renderer.drawPath(this.riderPath, this.riderPaint);
        // helmet
        this.riderPath.reset();
        let helmR = unit * 0.13;
        let helmY = topY + helmR;
        let kappa = 0.5523;
        this.riderPath.moveTo(point(cx + helmR, helmY));
        this.riderPath.cubicTo(point(cx + helmR, helmY - helmR * kappa), point(cx + helmR * kappa, helmY - helmR), point(cx, helmY - helmR));
        this.riderPath.cubicTo(point(cx - helmR * kappa, helmY - helmR), point(cx - helmR, helmY - helmR * kappa), point(cx - helmR, helmY));
        this.riderPath.cubicTo(point(cx - helmR, helmY + helmR * kappa), point(cx - helmR * kappa, helmY + helmR), point(cx, helmY + helmR));
        this.riderPath.cubicTo(point(cx + helmR * kappa, helmY + helmR), point(cx + helmR, helmY + helmR * kappa), point(cx + helmR, helmY));
        this.riderPath.close();
        this.riderPaint.color = Color.rgba(232, 226, 214, 245);
        renderer.drawPath(this.riderPath, this.riderPaint);
        // edge-on wheel
        this.riderPath.reset();
        let wheelR = unit * 0.24;
        let wheelCy = wheelY - wheelR;
        this.riderPath.moveTo(point(cx + 1.5, wheelCy - wheelR));
        this.riderPath.lineTo(point(cx + 1.5, wheelCy + wheelR));
        this.riderPath.lineTo(point(cx - 1.5, wheelCy + wheelR));
        this.riderPath.lineTo(point(cx - 1.5, wheelCy - wheelR));
        this.riderPath.close();
        this.riderPaint.color = Color.rgba(20, 22, 38, 220);
        renderer.drawPath(this.riderPath, this.riderPaint);
    }

    laneUnit(lane: i32, lanes: i32): f64 {
        if (lanes <= 2) {
            return lane == 0 ? -0.5 : 0.5;
        }
        return (lane - 1.5) * 0.5;
    }

    // The colour slot a lane draws with: two-lane rides cool-left, warm-right.
    colorSlot(lane: i32, lanes: i32): i32 {
        if (lanes <= 2) {
            return lane == 0 ? 0 : 2;
        }
        return lane < 0 ? 0 : lane > 3 ? 3 : lane;
    }

    // Screen y for a note this many ticks before the strike. Unclamped, so
    // markers and lines can run past the ring to the bottom of the road.
    noteY(ticksUntil: f64, lookTicks: f64, horizonY: f64, strikeY: f64): f64 {
        let u = ticksUntil / lookTicks;
        return strikeY - (strikeY - horizonY) * (1 - u);
    }

    halfWidthAt(y: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64): f64 {
        if (y <= horizonY) {
            return farHalf;
        }
        let k = clamp01((y - horizonY) / (strikeY - horizonY));
        return farHalf + (nearHalf - farHalf) * k;
    }

    // Half-width extended past the ring toward the bottom edge of the road.
    halfWidthExt(y: f64, h: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64): f64 {
        if (y <= strikeY) {
            return this.halfWidthAt(y, horizonY, strikeY, farHalf, nearHalf);
        }
        let bottomHalf = nearHalf * 1.18;
        let k = clamp01((y - strikeY) / (h - strikeY));
        return nearHalf + (bottomHalf - nearHalf) * k;
    }

    laneXAt(unit: f64, y: f64, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64): f64 {
        return cx + unit * this.halfWidthExt(y, h, horizonY, strikeY, farHalf, nearHalf);
    }

    override draw(renderer: Renderer): void {
        let started = this.pStarted != null && this.pStarted!.value;
        let finished = this.pFinished != null && this.pFinished!.value;
        let cover = this.pCover != null && this.pCover!.value > 0.5;
        if (!this.ready || (!started && !finished && !cover)) {
            return;
        }
        let buffer = board();
        let lanes = buffer.lanes >= 4 ? 4 : 2;
        let w = this.width;
        let h = this.height;
        let horizonY = h * 0.40;
        let strikeY = h * 0.80;
        let farHalf = w * 0.118;
        let nearHalf = w * (lanes == 4 ? 0.448 : 0.36);
        let cx = w * 0.5;
        let pulse = Math.exp(-this.beat * 4.2);
        let lookTicks = buffer.lookTicks > 1 ? buffer.lookTicks : LOOK_TICKS;

        this.drawHaze(renderer, w, horizonY, pulse);
        this.drawRoad(renderer, w, h, cx, horizonY, strikeY, farHalf, nearHalf);
        this.drawBeatLines(renderer, h, cx, horizonY, strikeY, farHalf, nearHalf, lookTicks);
        this.drawEdgeMarkers(renderer, h, cx, horizonY, strikeY, farHalf, nearHalf, lookTicks);
        this.drawLanes(renderer, w, h, cx, horizonY, strikeY, farHalf, nearHalf, lanes);
        if (this.pSkyOk == null || this.pSkyOk!.value < 0.5) {
            this.drawVectorTufts(renderer, h, cx, horizonY, strikeY, farHalf, nearHalf, lookTicks);
            this.drawVectorRider(renderer, w, h, cx);
        }
        // The sync screen keeps the road and the ring but not the notes:
        // falling ovals read as clutter over the calibration copy.
        let screen = this.pScreen != null ? this.pScreen!.value : "none";
        if (screen != "calibrate") {
            this.drawNotes(renderer, buffer, lanes, h, cx, horizonY, strikeY, farHalf, nearHalf, lookTicks);
        }
        let groove = this.pGroove != null ? clamp01(this.pGroove!.value) : 0.3;
        this.drawRing(renderer, cx, strikeY, nearHalf, pulse, groove);
        this.drawHints(renderer, lanes, h, cx, horizonY, strikeY, farHalf, nearHalf);
        if (this.flash < FLASH_TIME) {
            this.drawStrike(renderer, cx, strikeY, nearHalf, lanes);
        }
    }

    drawHaze(renderer: Renderer, w: f64, horizonY: f64, pulse: f64): void {
        this.hazeShape.reset();
        this.hazeShape.moveTo(point(0, horizonY - 46));
        this.hazeShape.lineTo(point(w, horizonY - 46));
        this.hazeShape.lineTo(point(w, horizonY + 18));
        this.hazeShape.lineTo(point(0, horizonY + 18));
        this.hazeShape.close();
        // The haze carries the route's accent: peach for First Light, gold
        // for Tailwind, a cooler lilac for Stormbreak.
        var hr = 244;
        var hg = 177;
        var hb = 131;
        if (this.route > 1.5 && this.route < 2.5) {
            hr = 240;
            hg = 205;
            hb = 150;
        } else if (this.route >= 2.5 && this.route < 3.5) {
            hr = 205;
            hg = 175;
            hb = 200;
        } else if (this.route >= 3.5 && this.route < 4.5) {
            hr = 150;
            hg = 205;
            hb = 200;
        } else if (this.route >= 4.5) {
            hr = 250;
            hg = 205;
            hb = 160;
        }
        this.hazePaint.color = Color.rgba(hr, hg, hb, 22 + <i32>(pulse * 10));
        renderer.drawPath(this.hazeShape, this.hazePaint);
    }

    drawRoad(renderer: Renderer, w: f64, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64): void {
        let bottomHalf = nearHalf * 1.18;
        this.roadShape.reset();
        this.roadShape.moveTo(point(cx - farHalf, horizonY));
        this.roadShape.lineTo(point(cx - nearHalf, strikeY));
        this.roadShape.lineTo(point(cx - bottomHalf, h));
        this.roadShape.lineTo(point(cx + bottomHalf, h));
        this.roadShape.lineTo(point(cx + nearHalf, strikeY));
        this.roadShape.lineTo(point(cx + farHalf, horizonY));
        this.roadShape.close();
        renderer.drawPath(this.roadShape, this.roadPaint);

        // Depth: a soft darker band from mid-road to the player.
        let midY = horizonY + (h - horizonY) * 0.46;
        let midHalf = this.halfWidthAt(midY, horizonY, strikeY, farHalf, nearHalf);
        if (midY > strikeY) {
            midHalf = nearHalf + (bottomHalf - nearHalf) * clamp01((midY - strikeY) / (h - strikeY));
        }
        this.shadeShape.reset();
        this.shadeShape.moveTo(point(cx - midHalf, midY));
        this.shadeShape.lineTo(point(cx - bottomHalf, h));
        this.shadeShape.lineTo(point(cx + bottomHalf, h));
        this.shadeShape.lineTo(point(cx + midHalf, midY));
        this.shadeShape.close();
        renderer.drawPath(this.shadeShape, this.shadePaint);
    }

    // Beat and bar lines travel with the notes on the same projection, so
    // rhythm is readable before a note arrives. Bars are the stronger lines.
    drawBeatLines(renderer: Renderer, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64, lookTicks: f64): void {
        let beatsPerBar = this.pBeatsPerBar != null ? <i32>this.pBeatsPerBar!.value : 4;
        if (beatsPerBar < 1) {
            beatsPerBar = 4;
        }
        let barTicks = TICKS_PER_BEAT * <f64>beatsPerBar;
        this.beatShape.reset();
        this.barShape.reset();
        let first = <i32>Math.ceil(this.ticks / TICKS_PER_BEAT);
        let last = <i32>Math.floor((this.ticks + lookTicks) / TICKS_PER_BEAT);
        for (let n = first; n <= last; n++) {
            let until = <f64>n * TICKS_PER_BEAT - this.ticks;
            let y = this.noteY(until, lookTicks, horizonY, strikeY);
            if (y < horizonY + 1 || y > strikeY - 1) {
                continue;
            }
            let half = this.halfWidthAt(y, horizonY, strikeY, farHalf, nearHalf) * 0.94;
            let k = clamp01((y - horizonY) / (strikeY - horizonY));
            let thick = 0.7 + 1.6 * k;
            let isBar = Math.abs((<f64>n * TICKS_PER_BEAT) % barTicks) < 0.5;
            let shape = isBar ? this.barShape : this.beatShape;
            shape.moveTo(point(cx - half, y - thick * 0.5));
            shape.lineTo(point(cx + half, y - thick * 0.5));
            shape.lineTo(point(cx + half, y + thick * 0.5));
            shape.lineTo(point(cx - half, y + thick * 0.5));
            shape.close();
        }
        renderer.drawPath(this.beatShape, this.beatPaint);
        renderer.drawPath(this.barShape, this.barPaint);
    }

    // Edge markers scroll with song time so the road reads as moving even
    // where no notes are, and its cadence follows the BPM. They run past the
    // ring down to the bottom edge.
    drawEdgeMarkers(renderer: Renderer, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64, lookTicks: f64): void {
        let belowTicks = lookTicks * (h - strikeY) / (strikeY - horizonY);
        this.markerShape.reset();
        let first = <i32>Math.ceil((this.ticks - belowTicks) / 6);
        let last = <i32>Math.floor((this.ticks + lookTicks) / 6);
        for (let n = first; n <= last; n++) {
            let until = <f64>n * 6 - this.ticks;
            let y = this.noteY(until, lookTicks, horizonY, strikeY);
            if (y < horizonY + 2 || y > h - 4) {
                continue;
            }
            let half = this.halfWidthExt(y, h, horizonY, strikeY, farHalf, nearHalf);
            let k = clamp01((y - horizonY) / (h - horizonY));
            let r = 1 + 2.4 * k;
            // Lantern posts flanking the path: a slim stem below the bead.
            let stem = r * 4.4;
            for (let side = -1; side <= 1; side += 2) {
                let px = cx + side * (half + r * 2.2);
                this.markerShape.moveTo(point(px - r * 0.28, y));
                this.markerShape.lineTo(point(px + r * 0.28, y));
                this.markerShape.lineTo(point(px + r * 0.28, y + stem));
                this.markerShape.lineTo(point(px - r * 0.28, y + stem));
                this.markerShape.close();
                ellipse(this.markerShape, px, y, r * 1.35, r);
            }
        }
        renderer.drawPath(this.markerShape, this.markerPaint);
    }

    // The fallback's cloud meadow: puffs flanking the road on the same
    // projection as the edge markers, so even without the GPU world the
    // roadside rushes past. Three soft lobes a tuft, jittered by their
    // sequence number, recycling in song time.
    drawVectorTufts(renderer: Renderer, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64, lookTicks: f64): void {
        let belowTicks = lookTicks * (h - strikeY) / (strikeY - horizonY);
        this.tuftShape.reset();
        let span = 9.0; // ticks between tuft recurrences across both sides
        let first = <i32>Math.floor((this.ticks - belowTicks) / span);
        let last = <i32>Math.ceil((this.ticks + lookTicks) / span);
        for (let n = first; n <= last; n++) {
            let until = <f64>n * span - this.ticks;
            let y = this.noteY(until, lookTicks, horizonY, strikeY);
            if (y < horizonY + 4 || y > h + 30) {
                continue;
            }
            let half = this.halfWidthExt(y, h, horizonY, strikeY, farHalf, nearHalf);
            let k = clamp01((y - horizonY) / (h - horizonY));
            let jitter = <f64>((n * 73) % 100) / 100.0;
            let jitter2 = <f64>((n * 37) % 100) / 100.0;
            let side = n % 2 == 0 ? -1.0 : 1.0;
            let puffX = cx + side * (half + (10 + jitter * 46) * (0.4 + 0.6 * k));
            let puffY = y + jitter2 * 12 - 6;
            let s = (9 + jitter * 18) * (0.25 + 0.75 * k);
            // three lobes: a wide base, a crown, a shoulder
            ellipse(this.tuftShape, puffX, puffY, s * 1.5, s * 0.72);
            ellipse(this.tuftShape, puffX - s * 0.5, puffY - s * 0.34, s * 0.82, s * 0.62);
            ellipse(this.tuftShape, puffX + s * 0.55, puffY - s * 0.22, s * 0.72, s * 0.55);
        }
        renderer.drawPath(this.tuftShape, this.tuftPaint);
    }

    drawLanes(renderer: Renderer, w: f64, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64, lanes: i32): void {
        let bottomHalf = nearHalf * 1.18;
        this.laneShape.reset();
        let dividers = lanes == 4 ? 3 : 1;
        for (let i = 1; i <= dividers; i++) {
            let unit = lanes == 4 ? (i - 2) * 0.5 : 0;
            this.laneShape.moveTo(point(cx + unit * farHalf, horizonY));
            this.laneShape.lineTo(point(cx + unit * nearHalf, strikeY));
            this.laneShape.lineTo(point(cx + unit * bottomHalf, h));
        }
        renderer.drawPath(this.laneShape, this.lanePaint);

        // The edge lines warm and brighten one step per awake musician.
        let level = this.edgeLevel;
        let r = <i32>Math.min(255, 244 + level * 2);
        let g = <i32>Math.min(255, 177 + level * 7);
        let b = <i32>Math.min(255, 131 + level * 4);
        let a = <i32>Math.min(235, 96 + level * 22);
        this.edgePaint.color = Color.rgba(r, g, b, a);
        this.edgeShape.reset();
        this.edgeShape.moveTo(point(cx - farHalf, horizonY));
        this.edgeShape.lineTo(point(cx - nearHalf, strikeY));
        this.edgeShape.lineTo(point(cx - bottomHalf, h));
        this.edgeShape.moveTo(point(cx + farHalf, horizonY));
        this.edgeShape.lineTo(point(cx + nearHalf, strikeY));
        this.edgeShape.lineTo(point(cx + bottomHalf, h));
        renderer.drawPath(this.edgeShape, this.edgePaint);
    }

    drawNotes(renderer: Renderer, buffer: NoteBuffer, lanes: i32, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64, lookTicks: f64): void {
        // One path per colour slot: a path drawn then changed in the same frame
        // renders stale geometry, so the whole batch is built before drawing.
        for (let i = 0; i < 4; i++) {
            this.tailShapes[i].reset();
            this.noteShapes[i].reset();
        }
        this.linkShape.reset();
        for (let i = buffer.count - 1; i >= 0; i--) {
            let lane = buffer.lane[i];
            let slot = this.colorSlot(lane, lanes);
            let unit = this.laneUnit(lane, lanes);
            let held = buffer.state[i] == 1;
            let y = this.noteY(buffer.ticksUntil[i], lookTicks, horizonY, strikeY);
            if (y < horizonY - 2 || y > strikeY + 2) {
                continue;
            }

            // Holds are a flat ribbon ending in a bar; a held note's ribbon
            // runs from the ring up to the release point and so shortens as
            // it is held. The ribbon tapers with perspective along its lane.
            if (buffer.lenTicks[i] >= 12) {
                let tailTicks = Math.min(buffer.lenTicks[i], lookTicks);
                let tailTop = y - (strikeY - horizonY) * (tailTicks / lookTicks);
                if (tailTop < horizonY) {
                    tailTop = horizonY;
                }
                let yBottom = held ? strikeY : y;
                let xb = this.laneXAt(unit, yBottom, h, cx, horizonY, strikeY, farHalf, nearHalf);
                let xt = this.laneXAt(unit, tailTop, h, cx, horizonY, strikeY, farHalf, nearHalf);
                let kb = clamp01((yBottom - horizonY) / (strikeY - horizonY));
                let kt = clamp01((tailTop - horizonY) / (strikeY - horizonY));
                let wb = (lanes == 4 ? 52 : 104) * (0.34 + 0.66 * kb) * 0.56;
                let wt = (lanes == 4 ? 52 : 104) * (0.34 + 0.66 * kt) * 0.56;
                let tail = this.tailShapes[slot];
                tail.moveTo(point(xb - wb * 0.5, yBottom));
                tail.lineTo(point(xt - wt * 0.5, tailTop));
                tail.lineTo(point(xt + wt * 0.5, tailTop));
                tail.lineTo(point(xb + wb * 0.5, yBottom));
                tail.close();
                // The end bar across the release point.
                if (!held) {
                    tail.moveTo(point(xt - wt * 0.8, tailTop - 1.4));
                    tail.lineTo(point(xt + wt * 0.8, tailTop - 1.4));
                    tail.lineTo(point(xt + wt * 0.8, tailTop + 1.4));
                    tail.lineTo(point(xt - wt * 0.8, tailTop + 1.4));
                    tail.close();
                }
            }
            if (held) {
                continue; // the head was struck; only the ribbon remains
            }
            let x = this.laneXAt(unit, y, h, cx, horizonY, strikeY, farHalf, nearHalf);
            let k = clamp01((y - horizonY) / (strikeY - horizonY));
            // A hoop standing on the road: its base rests on the note point,
            // its ring rises rider-high. Width follows the lane perspective,
            // height stretches past it so the gate reads upright, not flat.
            let noteW = (lanes == 4 ? 56 : 108) * (0.34 + 0.66 * k);
            let hoopH = noteW * 1.55;
            let ry = hoopH * 0.5;
            let rx = noteW * 0.5;
            let cy = y - ry * 0.92;
            ellipse(this.noteShapes[slot], x, cy, rx, ry);
            // The base: a bead of light where the hoop meets the road.
            let br = 1.6 + 2.2 * k;
            ellipse(this.noteShapes[slot], x, y, br * 1.5, br * 0.7);
        }
        // Chord connectors: a thin bar joins same-tick pairs.
        for (let i = 0; i < buffer.linkCount && i < 8; i++) {
            let y = this.noteY(buffer.linkUntil[i], lookTicks, horizonY, strikeY);
            if (y < horizonY - 2 || y > strikeY + 2) {
                continue;
            }
            let xa = this.laneXAt(this.laneUnit(buffer.linkA[i], lanes), y, h, cx, horizonY, strikeY, farHalf, nearHalf);
            let xb = this.laneXAt(this.laneUnit(buffer.linkB[i], lanes), y, h, cx, horizonY, strikeY, farHalf, nearHalf);
            let k = clamp01((y - horizonY) / (strikeY - horizonY));
            let thick = 2 + 3.2 * k;
            this.linkShape.moveTo(point(xa, y - thick * 0.5));
            this.linkShape.lineTo(point(xb, y - thick * 0.5));
            this.linkShape.lineTo(point(xb, y + thick * 0.5));
            this.linkShape.lineTo(point(xa, y + thick * 0.5));
            this.linkShape.close();
        }
        for (let i = 0; i < 4; i++) {
            renderer.drawPath(this.tailShapes[i], this.tailPaints[i]);
        }
        renderer.drawPath(this.linkShape, this.linkPaint);
        for (let i = 0; i < 4; i++) {
            renderer.drawPath(this.noteShapes[i], this.notePaints[i]);
            renderer.drawPath(this.noteShapes[i], this.hoopRims[i]);
        }
    }

    drawRing(renderer: Renderer, cx: f64, strikeY: f64, nearHalf: f64, pulse: f64, groove: f64): void {
        this.ringShape.reset();
        ellipse(this.ringShape, cx, strikeY, nearHalf * 0.98, 12 + pulse * 3);
        this.ringGlow.color = Color.rgba(255, 190, 120, 34 + <i32>(pulse * 34));
        renderer.drawPath(this.ringShape, this.ringGlow);
        this.ringPaint.color = Color.rgba(255, 222, 168, 170 + <i32>(pulse * 60));
        renderer.drawPath(this.ringShape, this.ringPaint);

        this.beadShape.reset();
        ellipse(this.beadShape, cx - nearHalf, strikeY, 3.4, 3.4);
        ellipse(this.beadShape, cx + nearHalf, strikeY, 3.4, 3.4);
        renderer.drawPath(this.beadShape, this.beadPaint);

        // The groove meter, diegetic: an arc of the ring fills with the
        // share of the pulse you are keeping.
        let rx = nearHalf * 1.07;
        let ry = 17 + pulse * 3;
        let span = groove * 6.2831853;
        this.ringArc.reset();
        for (let i = 0; i <= 24; i++) {
            let a = -1.5707963 + span * (<f64>i / 24.0);
            let px = cx + Math.cos(a) * rx;
            let py = strikeY + Math.sin(a) * ry;
            if (i == 0) {
                this.ringArc.moveTo(point(px, py));
            } else {
                this.ringArc.lineTo(point(px, py));
            }
        }
        this.groovePaint.color = Color.rgba(255, 208, 142, 80 + <i32>(130 * groove));
        renderer.drawPath(this.ringArc, this.groovePaint);

        // The visual metronome: a bead travels the ring once per beat and
        // closes on the strike point as the click lands.
        let beatA = -1.5707963 + this.beat * 6.2831853;
        let bx = cx + Math.cos(beatA) * rx;
        let by = strikeY + Math.sin(beatA) * ry;
        this.beadShape.reset();
        ellipse(this.beadShape, bx, by, 9 + pulse * 3, 9 + pulse * 3);
        this.grooveHalo.color = Color.rgba(255, 200, 120, 40 + <i32>(40 * pulse));
        renderer.drawPath(this.beadShape, this.grooveHalo);
        this.beadShape.reset();
        ellipse(this.beadShape, bx, by, 4.5 + pulse * 1.5, 4.5 + pulse * 1.5);
        renderer.drawPath(this.beadShape, this.grooveDot);
    }

    // Key caps under the lanes for the first bars of a four-lane ride, then
    // they fade. Gamepad labels replace them once a pad is seen; touch shows
    // nothing.
    drawHints(renderer: Renderer, lanes: i32, h: f64, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64): void {
        if (lanes != 4 || this.font == null) {
            return;
        }
        let mode = this.pHintMode != null ? <i32>this.pHintMode!.value : 1;
        if (mode == 0) {
            return;
        }
        let beatsPerBar = this.pBeatsPerBar != null ? this.pBeatsPerBar!.value : 4;
        let barTicks = TICKS_PER_BEAT * beatsPerBar;
        let endTicks = barTicks * HINT_BARS;
        if (this.ticks >= endTicks) {
            return;
        }
        let alpha = 1 - clamp01((this.ticks - endTicks + barTicks) / barTicks);
        let a = <i32>(150 * alpha);
        if (a <= 0) {
            return;
        }
        this.hintPaint.color = Color.rgba(255, 233, 204, a);
        for (let lane = 0; lane < 4; lane++) {
            let x = this.laneXAt(this.laneUnit(lane, 4), strikeY, h, cx, horizonY, strikeY, farHalf, nearHalf);
            let label = mode == 2 ? this.hintPads[lane] : this.hintKeys[lane];
            let bounds = label.bounds();
            let w = bounds.v1.x - bounds.v0.x;
            renderer.save();
            renderer.transform(Mat2D.withTranslation(<f32>(x - w * 0.5 - bounds.v0.x), <f32>(strikeY + 30 - bounds.v0.y)));
            label.draw(renderer);
            renderer.restore();
        }
    }

    // Strike feedback in the lane on the frame of the judgement: perfect is a
    // bright splat with a thin ring, great and good splat smaller, a miss dims
    // the lane's ring segment red, and the grade word drifts up and fades.
    drawStrike(renderer: Renderer, cx: f64, strikeY: f64, nearHalf: f64, lanes: i32): void {
        if (this.flashLane < 0) {
            return;
        }
        let t = clamp01(this.flash / FLASH_TIME);
        let fade = 1 - t;
        let unit = this.laneUnit(this.flashLane, lanes);
        let laneW = nearHalf * (lanes == 4 ? 0.5 : 1);
        let x = cx + unit * nearHalf;
        this.flashShape.reset();

        if (this.flashGrade == 3) {
            if (this.flash < MISS_TIME) {
                let mfade = 1 - this.flash / MISS_TIME;
                this.missPaint.color = Color.rgba(178, 42, 48, <i32>(150 * mfade));
                ellipse(this.flashShape, x, strikeY, laneW * 0.3, 12);
                renderer.drawPath(this.flashShape, this.missPaint);
            }
        } else {
            let scale = this.flashGrade == 0 ? 1 : this.flashGrade == 1 ? 0.68 : 0.5;
            let a = <i32>(110 * fade * scale);
            if (this.flashGrade == 0) {
                this.flashPaint.color = Color.rgba(255, 226, 150, a);
            } else if (this.flashGrade == 1) {
                this.flashPaint.color = Color.rgba(180, 235, 200, a);
            } else {
                this.flashPaint.color = Color.rgba(170, 205, 238, a);
            }
            ellipse(this.flashShape, x, strikeY, laneW * 0.3 * scale + t * 8, 11 * scale + t * 4);
            renderer.drawPath(this.flashShape, this.flashPaint);

            if (this.flashGrade == 0) {
                this.flashShape.reset();
                let rx = laneW * (0.2 + 0.5 * t);
                let ry = 8 + 9 * t;
                ellipse(this.flashShape, x, strikeY, rx, ry);
                this.splatRingPaint.color = Color.rgba(255, 232, 170, <i32>(160 * fade));
                renderer.drawPath(this.flashShape, this.splatRingPaint);
            }
        }

        // The grade word drifts up and fades over the flash window.
        if (this.font != null && this.gradeStyle != null) {
            let word = this.flashGrade == 0 ? "perfect"
                : this.flashGrade == 1 ? "great"
                : this.flashGrade == 2 ? "good" : "miss";
            if (word != this.gradeWord) {
                this.gradeWord = word;
                this.gradeText.clear();
                this.gradeText.append(word, this.gradeStyle!);
            }
            let wa = <i32>(220 * fade);
            if (this.flashGrade == 0) {
                this.gradePaint.color = Color.rgba(255, 226, 150, wa);
            } else if (this.flashGrade == 1) {
                this.gradePaint.color = Color.rgba(180, 235, 200, wa);
            } else if (this.flashGrade == 2) {
                this.gradePaint.color = Color.rgba(170, 205, 238, wa);
            } else {
                this.gradePaint.color = Color.rgba(238, 120, 120, wa);
            }
            let bounds = this.gradeText.bounds();
            let w = bounds.v1.x - bounds.v0.x;
            let rise = 26 + t * 20;
            renderer.save();
            renderer.transform(Mat2D.withTranslation(
                <f32>(x - w * 0.5 - bounds.v0.x),
                <f32>(strikeY - rise - bounds.v0.y)
            ));
            this.gradeText.draw(renderer);
            renderer.restore();
        }
    }
}
