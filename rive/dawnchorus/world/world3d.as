import { Layout, Context } from "rive/host";

// Wire-up stub: sky, road, camera, board and characters land here.
export class World extends Layout {
    override init(context: Context): bool {
        context.log("dawnchorus world ready");
        return true;
    }
}
