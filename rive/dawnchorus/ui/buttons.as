// The button contract between UI and Core (contract 3.4): UI fills this list
// with the hit rectangles it draws each frame; Core tests pointer presses
// against it and moves a focus index over the same entries for keys and
// gamepad. One shared module instance, like core/notes.as for the board.

export const BTN_CRUISE: i32 = 10;
export const BTN_RHYTHM: i32 = 11;
export const BTN_VIRTUOSO: i32 = 12;
export const BTN_HOWTO: i32 = 13;
export const BTN_SYNC: i32 = 14;
export const BTN_SKIP: i32 = 20;
export const BTN_MINUS: i32 = 21;
export const BTN_PLUS: i32 = 22;
export const BTN_DONE: i32 = 23;
export const BTN_PAUSE: i32 = 30;
export const BTN_RESUME: i32 = 31;
export const BTN_RESTART: i32 = 32;
export const BTN_QUIT: i32 = 33;
export const BTN_AGAIN: i32 = 40;
export const BTN_LEVELS: i32 = 41;
export const BTN_ENCORE: i32 = 42;
export const BTN_ROUTE1: i32 = 50;
export const BTN_ROUTE2: i32 = 51;
export const BTN_ROUTE3: i32 = 52;
export const BTN_DAILY: i32 = 53;
export const BTN_ROUTE4: i32 = 54;
export const BTN_ROUTE5: i32 = 55;

const MAX_BUTTONS = 24;

export class ButtonList {
    count: i32 = 0;
    // Index of the focused button, owned by Core; -1 = nothing focused.
    focus: i32 = -1;
    id: StaticArray<i32> = new StaticArray<i32>(MAX_BUTTONS);
    x: StaticArray<f64> = new StaticArray<f64>(MAX_BUTTONS);
    y: StaticArray<f64> = new StaticArray<f64>(MAX_BUTTONS);
    w: StaticArray<f64> = new StaticArray<f64>(MAX_BUTTONS);
    h: StaticArray<f64> = new StaticArray<f64>(MAX_BUTTONS);
    enabled: StaticArray<bool> = new StaticArray<bool>(MAX_BUTTONS);

    clear(): void {
        this.count = 0;
    }

    push(id: i32, x: f64, y: f64, w: f64, h: f64, enabled: bool): void {
        if (this.count >= MAX_BUTTONS) {
            return;
        }
        let i = this.count;
        this.id[i] = id;
        this.x[i] = x;
        this.y[i] = y;
        this.w[i] = w;
        this.h[i] = h;
        this.enabled[i] = enabled;
        this.count++;
    }

    // The enabled button under (px, py), or -1.
    hitAt(px: f64, py: f64): i32 {
        for (let i = 0; i < this.count; i++) {
            if (!this.enabled[i]) {
                continue;
            }
            if (px >= this.x[i] && px < this.x[i] + this.w[i]
                && py >= this.y[i] && py < this.y[i] + this.h[i]) {
                return i;
            }
        }
        return -1;
    }

    // Move focus to the enabled button nearest in a direction: dx/dy is -1, 0
    // or 1. Candidates off-axis score worse, so a column of buttons still
    // resolves left/right sensibly.
    moveFocus(dx: i32, dy: i32): bool {
        let enabled = 0;
        for (let i = 0; i < this.count; i++) {
            if (this.enabled[i]) {
                enabled++;
            }
        }
        if (enabled == 0) {
            this.focus = -1;
            return false;
        }
        if (this.focus < 0 || this.focus >= this.count || !this.enabled[this.focus]) {
            this.focus = this.firstEnabled();
            return true;
        }
        let cx = this.x[this.focus] + this.w[this.focus] * 0.5;
        let cy = this.y[this.focus] + this.h[this.focus] * 0.5;
        let best = -1;
        let bestScore = 1e30;
        for (let i = 0; i < this.count; i++) {
            if (i == this.focus || !this.enabled[i]) {
                continue;
            }
            let bx = this.x[i] + this.w[i] * 0.5 - cx;
            let by = this.y[i] + this.h[i] * 0.5 - cy;
            let forward = bx * <f64>dx + by * <f64>dy;
            if (forward <= 1) {
                continue;
            }
            let side = dx != 0 ? Math.abs(by) : Math.abs(bx);
            let score = forward + side * 4;
            if (score < bestScore) {
                bestScore = score;
                best = i;
            }
        }
        if (best < 0) {
            return false;
        }
        this.focus = best;
        return true;
    }

    firstEnabled(): i32 {
        for (let i = 0; i < this.count; i++) {
            if (this.enabled[i]) {
                return i;
            }
        }
        return -1;
    }
}

let shared: ButtonList? = null;

export function buttons(): ButtonList {
    if (shared == null) {
        shared = new ButtonList();
    }
    return shared!;
}

// Recompute the shared list for a screen index, matching ui/ui.as layout.
// Core calls this before hit-testing or reading the focus id, because the
// draw pass may not run between advances (headless) and the drawn list can
// be stale.
export function buttonsFor(screen: i32, w: f64, h: f64, keypad: bool, unlock2: bool, unlock3: bool, unlock4: bool, unlock5: bool): ButtonList {
    let list = buttons();
    list.clear();
    let cx = w * 0.5;
    if (screen == 1) {
        let cardW = Math.min(w * 0.82, 480);
        let left = cx - cardW * 0.5;
        let cardsY = Math.max(h * 0.24, h * 0.14 + 64);
        let routeH = Math.max(40, Math.min(62, h * 0.075));
        let routeGap = Math.min(10, cardW * 0.03);
        let routeW = (cardW - routeGap * 2) / 3;
        let routeIds = [BTN_ROUTE1, BTN_ROUTE2, BTN_ROUTE3];
        for (let i = 0; i < 3; i++) {
            let open = i == 0 || (i == 1 && unlock2) || (i == 2 && unlock3);
            list.push(routeIds[i], left + <f64>i * (routeW + routeGap), cardsY, routeW, routeH, open);
        }
        // Routes 4-5: a second row of two cards.
        let row2Y = cardsY + routeH + routeGap;
        let w2 = (cardW - routeGap) * 0.5;
        list.push(BTN_ROUTE4, left, row2Y, w2, routeH, unlock4);
        list.push(BTN_ROUTE5, left + w2 + routeGap, row2Y, w2, routeH, unlock5);
        let y = cardsY + routeH * 2 + routeGap + Math.min(14, h * 0.02) * 1.5;
        let rowH = Math.max(42, Math.min(64, h * 0.088));
        let gap = Math.min(14, h * 0.02);
        let ids = [BTN_CRUISE, BTN_RHYTHM, BTN_VIRTUOSO];
        for (let i = 0; i < 3; i++) {
            // All three levels are always enabled: Virtuoso is a real
            // four-zone touch mode, so it no longer waits for a keyboard
            // or gamepad to have been seen. The keypad argument is kept
            // for signature compatibility with Core callers.
            list.push(ids[i], left, y, cardW, rowH, true);
            y += rowH + gap;
        }
        let sy = Math.min(y + 8, h - 54);
        // Three abutting thirds: how-to, the daily ride toggle, sync.
        let third = cardW / 3;
        list.push(BTN_HOWTO, left, sy, third, 40, true);
        list.push(BTN_DAILY, left + third, sy, third, 40, true);
        list.push(BTN_SYNC, left + third * 2, sy, cardW - third * 2, 40, true);
    } else if (screen == 2) {
        list.push(BTN_SKIP, w - 92, h * 0.055, 68, 34, true);
    } else if (screen == 3) {
        let bw = 84;
        let by = h * 0.87;
        list.push(BTN_MINUS, cx - bw - 70, by, bw, 40, true);
        list.push(BTN_PLUS, cx + 70, by, bw, 40, true);
        list.push(BTN_DONE, cx - 40, by + 52, 80, 40, true);
    } else if (screen == 4) {
        list.push(BTN_PAUSE, cx - 17, 14, 34, 30, true);
    } else if (screen == 5) {
        let bw = Math.min(w * 0.62, 260);
        let by = h * 0.44;
        let bh = 46;
        list.push(BTN_RESUME, cx - bw * 0.5, by, bw, bh, true);
        list.push(BTN_RESTART, cx - bw * 0.5, by + bh + 12, bw, bh, true);
        list.push(BTN_QUIT, cx - bw * 0.5, by + (bh + 12) * 2, bw, bh, true);
    } else if (screen == 6) {
        let bw = Math.min(w * 0.29, 140);
        let gap = 8;
        let x0 = cx - (bw * 3 + gap * 2) * 0.5;
        let by = h * 0.78;
        list.push(BTN_AGAIN, x0, by, bw, 46, true);
        list.push(BTN_ENCORE, x0 + bw + gap, by, bw, 46, true);
        list.push(BTN_LEVELS, x0 + (bw + gap) * 2, by, bw, 46, true);
    }
    if (list.focus >= list.count) {
        list.focus = -1;
    }
    return list;
}
