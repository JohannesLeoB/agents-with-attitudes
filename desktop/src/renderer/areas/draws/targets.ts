import { registerTarget } from "../../core/checkout";
import { notify } from "../../core/notices";
import { t } from "../../core/texts";
import { addToBoard, boardChoices } from "./drafts";

registerTarget({
  id: "board",
  label: t("draws.editor.board"),
  choices: boardChoices,
  run: (pieces, choice) => {
    if (!choice) return;
    const { undo, redo } = addToBoard(choice, pieces);
    notify(t("draws.checkout.board", choice.replace("/", " · ")), undo, { redo });
  },
});
