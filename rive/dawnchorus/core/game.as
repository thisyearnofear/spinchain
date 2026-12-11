import { Layout, Context } from "rive/host";

// Wire-up stub: the song clock, input, judging and scoring land here.
export class GameCore extends Layout {
    override init(context: Context): bool {
        context.log("dawnchorus core ready");
        return true;
    }
}
