import { Layout, Context } from "rive/host";

// Main-lane sound: pre-rendered fallback mix, one-shots, count-in and voice.
export class RideSound extends Layout {
    override init(context: Context): bool {
        context.log("dawnchorus sound ready");
        return true;
    }
}
