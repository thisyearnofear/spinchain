// The board (contract 3.5): a lantern-lit road at dawn, two or four lanes, and
// the next 64 notes Core hands over in the shared buffer. Everything is vector
// and drawn over the sky; no post effects, no camera shake.

import { Layout, Context } from "rive/host";
import { Renderer } from "rive/renderer";
import { Vector } from "rive/vector";
import { Path } from "rive/path";
import { Paint, PaintStyle, StrokeCap, BlendMode } from "rive/paint";
import { Color } from "rive/color";
import { PropertyNumber, PropertyBoolean } from "rive/data";

import { board, NoteBuffer } from "../core/notes";

const LOOK_TICKS: f64 = 60;
const FLASH_TIME: f64 = 0.24;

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

    lastHitSeq: i32 = 0;
    flashLane: i32 = -1;
    flashGrade: i32 = 3;
    flash: f64 = 0;
    beat: f64 = 0;
    ready: bool = false;

    roadShape: Path = new Path();
    laneShape: Path = new Path();
    edgeShape: Path = new Path();
    hazeShape: Path = new Path();
    shadeShape: Path = new Path();
    ringShape: Path = new Path();
    noteShape: Path = new Path();
    tailShape: Path = new Path();
    flashShape: Path = new Path();
    beadShape: Path = new Path();

    roadPaint: Paint = new Paint();
    shadePaint: Paint = new Paint();
    hazePaint: Paint = new Paint();
    lanePaint: Paint = new Paint();
    edgePaint: Paint = new Paint();
    ringPaint: Paint = new Paint();
    ringGlow: Paint = new Paint();
    notePaint: Paint = new Paint();
    noteRim: Paint = new Paint();
    tailPaint: Paint = new Paint();
    beadPaint: Paint = new Paint();
    flashPaint: Paint = new Paint();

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
        this.lanePaint.color = Color.rgba(255, 233, 214, 30);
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
        this.ringGlow.feather = 18;
        this.ringGlow.blendMode = BlendMode.additive;

        this.notePaint.style = PaintStyle.fill;
        this.notePaint.color = Color.rgba(255, 232, 198, 236);
        this.notePaint.feather = 1.2;
        this.noteRim.style = PaintStyle.stroke;
        this.noteRim.color = Color.rgba(255, 176, 104, 190);
        this.noteRim.thickness = 1.4;
        this.tailPaint.style = PaintStyle.fill;
        this.tailPaint.color = Color.rgba(255, 205, 150, 64);

        this.beadPaint.style = PaintStyle.fill;
        this.beadPaint.color = Color.rgba(255, 226, 178, 220);
        this.beadPaint.feather = 5;
        this.flashPaint.style = PaintStyle.fill;
        this.flashPaint.blendMode = BlendMode.additive;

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
        let seq = this.pHitSeq != null ? <i32>this.pHitSeq!.value : 0;
        if (seq != this.lastHitSeq) {
            this.lastHitSeq = seq;
            this.flashLane = this.pHitLane != null ? <i32>this.pHitLane!.value : -1;
            this.flashGrade = this.pHitGrade != null ? <i32>this.pHitGrade!.value : 3;
            this.flash = FLASH_TIME;
        }
        this.flash -= seconds;
        if (this.flash < 0) {
            this.flash = 0;
        }
        return true;
    }

    laneUnit(lane: i32, lanes: i32): f64 {
        if (lanes <= 2) {
            return lane == 0 ? -0.5 : 0.5;
        }
        return (lane - 1.5) * 0.5;
    }

    noteY(ticksUntil: f64, lookTicks: f64, horizonY: f64, strikeY: f64): f64 {
        let u = clamp01(ticksUntil / lookTicks);
        return strikeY - (strikeY - horizonY) * (1 - u);
    }

    halfWidthAt(y: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64): f64 {
        if (y <= horizonY) {
            return farHalf;
        }
        let k = clamp01((y - horizonY) / (strikeY - horizonY));
        return farHalf + (nearHalf - farHalf) * k;
    }

    override draw(renderer: Renderer): void {
        let started = this.pStarted != null && this.pStarted!.value;
        let finished = this.pFinished != null && this.pFinished!.value;
        if (!this.ready || (!started && !finished)) {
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
        this.drawLanes(renderer, w, h, cx, horizonY, strikeY, farHalf, nearHalf, lanes);
        this.drawNotes(renderer, buffer, lanes, cx, horizonY, strikeY, farHalf, nearHalf, lookTicks);
        this.drawRing(renderer, cx, strikeY, nearHalf, pulse);
        if (this.flash > 0) {
            this.drawFlash(renderer, cx, strikeY, nearHalf, lanes);
        }
    }

    drawHaze(renderer: Renderer, w: f64, horizonY: f64, pulse: f64): void {
        this.hazeShape.reset();
        this.hazeShape.moveTo(point(0, horizonY - 46));
        this.hazeShape.lineTo(point(w, horizonY - 46));
        this.hazeShape.lineTo(point(w, horizonY + 18));
        this.hazeShape.lineTo(point(0, horizonY + 18));
        this.hazeShape.close();
        this.hazePaint.color = Color.rgba(244, 177, 131, 22 + <i32>(pulse * 10));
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

        this.edgeShape.reset();
        this.edgeShape.moveTo(point(cx - farHalf, horizonY));
        this.edgeShape.lineTo(point(cx - nearHalf, strikeY));
        this.edgeShape.lineTo(point(cx - bottomHalf, h));
        this.edgeShape.moveTo(point(cx + farHalf, horizonY));
        this.edgeShape.lineTo(point(cx + nearHalf, strikeY));
        this.edgeShape.lineTo(point(cx + bottomHalf, h));
        renderer.drawPath(this.edgeShape, this.edgePaint);
    }

    drawNotes(renderer: Renderer, buffer: NoteBuffer, lanes: i32, cx: f64, horizonY: f64, strikeY: f64, farHalf: f64, nearHalf: f64, lookTicks: f64): void {
        // One path for every note: a path drawn then changed in the same frame
        // renders stale geometry, so the whole batch is built before drawing.
        this.tailShape.reset();
        this.noteShape.reset();
        for (let i = buffer.count - 1; i >= 0; i--) {
            let y = this.noteY(buffer.ticksUntil[i], lookTicks, horizonY, strikeY);
            if (y < horizonY - 2 || y > strikeY + 2) {
                continue;
            }
            let unit = this.laneUnit(buffer.lane[i], lanes);
            let half = this.halfWidthAt(y, horizonY, strikeY, farHalf, nearHalf);
            let x = cx + unit * half;
            let k = clamp01((y - horizonY) / (strikeY - horizonY));
            let noteW = (lanes == 4 ? 52 : 104) * (0.34 + 0.66 * k);
            let noteH = (lanes == 4 ? 16 : 20) * (0.5 + 0.5 * k);

            if (buffer.lenTicks[i] >= 12) {
                let tailTicks = Math.min(buffer.lenTicks[i], lookTicks);
                let tailTop = y - (strikeY - horizonY) * (tailTicks / lookTicks);
                roundRect(this.tailShape, x - noteW * 0.34, tailTop, noteW * 0.68, y - tailTop + noteH * 0.5, noteW * 0.3);
            }
            roundRect(this.noteShape, x - noteW * 0.5, y - noteH * 0.5, noteW, noteH, noteH * 0.55);
        }
        renderer.drawPath(this.tailShape, this.tailPaint);
        renderer.drawPath(this.noteShape, this.notePaint);
        renderer.drawPath(this.noteShape, this.noteRim);
    }

    drawRing(renderer: Renderer, cx: f64, strikeY: f64, nearHalf: f64, pulse: f64): void {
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
    }

    drawFlash(renderer: Renderer, cx: f64, strikeY: f64, nearHalf: f64, lanes: i32): void {
        if (this.flashLane < 0) {
            return;
        }
        let unit = this.laneUnit(this.flashLane, lanes);
        let laneW = nearHalf * (lanes == 4 ? 0.5 : 1);
        let x = cx + unit * nearHalf;
        let a = <i32>Math.round(84 * (this.flash / FLASH_TIME));
        if (this.flashGrade == 0) {
            this.flashPaint.color = Color.rgba(255, 217, 138, a);
        } else if (this.flashGrade == 1) {
            this.flashPaint.color = Color.rgba(168, 230, 193, a);
        } else if (this.flashGrade == 2) {
            this.flashPaint.color = Color.rgba(168, 200, 230, a);
        } else {
            this.flashPaint.color = Color.rgba(230, 122, 122, a);
        }
        this.flashShape.reset();
        ellipse(this.flashShape, x, strikeY, laneW * 0.26, 11);
        renderer.drawPath(this.flashShape, this.flashPaint);
    }
}
