// Every checkout target in one table: where material from a source (the Stash) can be handed to. core/checkout.ts is the mechanism;
// each area only exports the plain function its target calls.
import { connect, connectable } from "./core/bridge";
import { registerTarget, type Piece } from "./core/checkout";
import { fail, notify } from "./core/notices";
import { t } from "./core/texts";
import { addPiecesToBoard, boardChoices } from "./areas/draws/drafts";
import { composeMaterialList } from "./areas/mail/model";
import { addMaterial, find, label, MATERIAL_PARTS, projectChoices } from "./areas/projects/model";
import { exportPiecesPdf, placeApplianceList } from "./areas/stash/cards";
import { exportPiecesCsv, exportPiecesZip, takeFromStock } from "./areas/stash/model";

registerTarget({ id: "board", label: t("draws.editor.board"), choices: boardChoices, empty: t("stash.checkout.noBoard"), run: addPiecesToBoard });
registerTarget({ id: "mail", label: t("mail.neueMailMitListe"), run: composeMaterialList });
for (const part of MATERIAL_PARTS)
  registerTarget({ id: part, label: t("projects.part." + part), choices: projectChoices, empty: t("stash.checkout.noProject"), run: (pieces, choice) => addMaterial(pieces, choice, part) });
registerTarget({ id: "take", label: t("stash.ausDemLagerEntnehmen"), run: takeFromStock });
registerTarget({ id: "csv", label: t("stash.listeAlsCsv"), run: exportPiecesCsv });
registerTarget({ id: "samples", label: t("stash.musterlisteAlsPdf"), paper: true, run: exportPiecesPdf });
registerTarget({ id: "appliances", label: t("stash.geraeteliste"), choices: projectChoices, paper: true, run: placeApplianceList });
registerTarget({ id: "zip", label: t("stash.listeAlsZip"), run: exportPiecesZip });

/** The offer target: the pieces become the positions of an offer draft in sevDesk for the project's customer. */
async function draftOffer(pieces: Piece[], choice?: string) {
  const project = find(choice ?? "");
  const customer = project?.facts.customer || project?.customer;
  if (!project || !customer) return void fail(t("stash.checkout.offerNoCustomer"));
  const positions = pieces.map((piece) => ({ label: piece.title, amountNet: (piece.price ?? 0) * piece.amount }));
  const answer = await connect<string>("sevdesk", "saveOffer", { customer, title: label(project), positions });
  if ("error" in answer) fail(t(answer.error.key, ...answer.error.args));
  else notify(answer.value);
}
if (connectable()) registerTarget({ id: "offer", label: t("stash.checkout.offer"), choices: projectChoices, empty: t("stash.checkout.noProject"), run: draftOffer });
