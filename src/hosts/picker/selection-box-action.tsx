import { Action, Icon, Toast, showToast } from "@raycast/api";
import type { DesktopBrowse } from "../shared/desktop-browse";

export function SelectionBoxAction({ model }: { model: DesktopBrowse }) {
  const shown = model.showsSelectionBoxes;
  return <Action title={shown ? "Hide Selection Boxes" : "Show Selection Boxes"} icon={shown ? Icon.EyeDisabled : Icon.Eye}
    shortcut={{ modifiers: ["cmd", "shift"], key: "b" }}
    onAction={async () => {
      try { await model.setShowSelectionBoxes(!shown); }
      catch (error) { await showToast({ style: Toast.Style.Failure, title: "Couldn’t save Selection Boxes", message: String(error) }); }
    }} />;
}
