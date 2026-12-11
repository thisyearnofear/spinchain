import { Layout, Context } from "rive/host";

// Wire-up stub: the HUD overlay. Screens are component artboards in ui.rml.
export class Hud extends Layout {
    override init(context: Context): bool {
        context.log("dawnchorus ui ready");
        return true;
    }
}
