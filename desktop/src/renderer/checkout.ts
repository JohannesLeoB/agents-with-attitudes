// Every checkout target in one table: where material from a source (the Stash) can be handed to. core/checkout.ts is the mechanism;
// each area only exports the plain function its target calls.
import { registerTarget } from "./core/checkout";
import { t } from "./core/texts";
import { addPiecesToBoard, boardChoices } from "./areas/draws/drafts";
import { composeMaterialList } from "./areas/mail/model";
import { addMaterial, MATERIAL_PARTS, projectChoices } from "./areas/projects/model";
import { exportPiecesPdf, placeApplianceList } from "./areas/stash/cards";
import { exportPiecesCsv, exportPiecesZip, takeFromStock } from "./areas/stash/model";

registerTarget({ id: "board", label: t("draws.editor.board"), choices: boardChoices, empty: t("stash.checkout.noBoard"), run: addPiecesToBoard });
registerTarget({ id: "mail", label: t("mail.neueMailMitListe"), run: composeMaterialList });
for (const part of MATERIAL_PARTS)
  registerTarget({ id: part, label: t("projects.part." + part), choices: projectChoices, empty: t("stash.checkout.noProject"), run: (pieces, choice) => addMaterial(pieces, choice, part) });
registerTarget({ id: "take", label: t("stash.ausDemLagerEntnehmen"), run: takeFromStock });
registerTarget({ id: "csv", label: t("stash.listeAlsCsv"), run: exportPiecesCsv });
registerTarget({ id: "samples", label: t("stash.musterlisteAlsPdf"), run: exportPiecesPdf });
registerTarget({ id: "appliances", label: t("stash.geraeteliste"), choices: projectChoices, run: placeApplianceList });
registerTarget({ id: "zip", label: t("stash.listeAlsZip"), run: exportPiecesZip });
