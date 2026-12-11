import { Layout, Context } from "rive/host";

import { board } from "../core/notes";

// Wire-up stub: sky, road, camera, board and characters land here. Until the
// board is drawn, log once when Core's shared buffer first has notes, which
// proves both scripts see the same module instance (contract 3.5).
export class World extends Layout {
    ctx: Context? = null;
    sawBoard: bool = false;
    clock: f64 = 0;

    override init(context: Context): bool {
        this.ctx = context;
        context.log("dawnchorus world ready");
        return true;
    }

    override advance(seconds: f64): bool {
        this.clock += seconds;
        if (!this.sawBoard) {
            let buffer = board();
            if (buffer.count > 0) {
                this.sawBoard = true;
                if (this.ctx != null) {
                    this.ctx!.log("world: board sees " + (<i64>buffer.count).toString() + " note(s), first lane " + (<i64>buffer.lane[0]).toString() + " in " + (<i64>Math.round(buffer.ticksUntil[0] * 1000)).toString() + " mticks");
                }
            }
        }
        return true;
    }
}
