// The board buffer Core fills and World draws (contract 3.5). A library, so
// both scripts import the same module instance and the same arrays.

export class NoteBuffer {
    count: i32 = 0;
    lanes: i32 = 4;
    lookTicks: f64 = 60;
    // Contract 3.5: the next 64 notes.
    lane: StaticArray<i32> = new StaticArray<i32>(64);
    ticksUntil: StaticArray<f64> = new StaticArray<f64>(64);
    lenTicks: StaticArray<f64> = new StaticArray<f64>(64);
    state: StaticArray<i32> = new StaticArray<i32>(64);
    // Chord connectors: up to 8 same-tick lane pairs to join with a bar.
    linkCount: i32 = 0;
    linkA: StaticArray<i32> = new StaticArray<i32>(8);
    linkB: StaticArray<i32> = new StaticArray<i32>(8);
    linkUntil: StaticArray<f64> = new StaticArray<f64>(8);
    // Practice onboarding: the first low-level ride of a session waits for
    // two real strokes before the count-in. 0 = off, 1 = left pad, 2 = right.
    practice: i32 = 0;
    // Pad ages for the HUD medallions: seconds since the last real press or
    // judged hit per lane; 1 means idle.
    pressAge: StaticArray<f64> = new StaticArray<f64>(4);
    hitAge: StaticArray<f64> = new StaticArray<f64>(4);
    // The score the rider wears: the last four judged lane strikes as
    // 1-based slot ids (0 = empty), streamed to the cloak shader.
    scoreThread: StaticArray<f32> = new StaticArray<f32>(4);
    // Set when Core auto-pauses an idle ride so the pause screen can say why.
    idlePause: bool = false;

    age(seconds: f64): void {
        for (let i = 0; i < 4; i++) {
            if (this.pressAge[i] < 1) {
                this.pressAge[i] = Math.min(1, this.pressAge[i] + seconds);
            }
            if (this.hitAge[i] < 1) {
                this.hitAge[i] = Math.min(1, this.hitAge[i] + seconds);
            }
        }
    }

    clear(): void {
        this.count = 0;
        this.linkCount = 0;
    }

    push(lane: i32, ticksUntil: f64, lenTicks: f64, state: i32): void {
        if (this.count >= 64) {
            return;
        }
        this.lane[this.count] = lane;
        this.ticksUntil[this.count] = ticksUntil;
        this.lenTicks[this.count] = lenTicks;
        this.state[this.count] = state;
        this.count++;
    }
}

let sharedBuffer: NoteBuffer? = null;

export function board(): NoteBuffer {
    if (sharedBuffer == null) {
        sharedBuffer = new NoteBuffer();
    }
    return sharedBuffer!;
}
