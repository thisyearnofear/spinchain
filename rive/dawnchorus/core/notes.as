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

    clear(): void {
        this.count = 0;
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
