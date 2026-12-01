// Every checkout target in one table: where material from a source (the Stash) can be handed to. core/checkout.ts is the mechanism;
// each area only exports the plain function its target calls.
import { connect, connectable } from "./core/bridge";
import { registerTarget, type Piece } from "./core/checkout";
import { fail, notify, reason } from "./core/notices";
import { said, t } from "./core/texts";
import { addPiecesToBoard, boardChoices } from "./areas/draws/drafts";
import { composeMaterialList } from "./areas/mail/model";
import { addFiles, addMaterial, find, label, MATERIAL_PARTS, projectChoices, roleFolder } from "./areas/projects/model";
import { takeFromStock } from "./areas/stash/model";
import { PrintedList } from "./chrome";
import { saveZip } from "./core/bridge";
import { toCsv } from "./core/csv";
import { exportFile, fileBlob } from "./core/files";
import { pageSize } from "./core/paper";
import { pdf, pdfBlob } from "./core/print";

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
  if ("error" in answer) fail(said(answer.error));
  else notify(answer.value);
}
if (connectable()) registerTarget({ id: "offer", label: t("stash.checkout.offer"), choices: projectChoices, empty: t("stash.checkout.noProject"), run: draftOffer });

/** Checkout to a list: the pieces as a CSV file, one column per value name. */
function piecesCsv(pieces: Piece[]) {
  const names = [...new Set(pieces.flatMap((p) => p.values.map(([name]) => name)))];
  const rows = pieces.map((p) => [p.title, p.amount, p.unit, ...names.map((name) => p.values.find(([n]) => n === name)?.[1] ?? ""), p.origin]);
  return toCsv([[t("stash.list.column.title"), t("stash.export.column.quantity"), t("stash.export.column.unit"), ...names, t("stash.fact.group.origin")], ...rows]);
}

function exportPiecesCsv(pieces: Piece[]) {
  void exportFile(t("stash.list.fileName"), piecesCsv(pieces));
}

/** Checkout to a zip: the list and the pieces' files in one archive, written into Downloads. */
async function exportPiecesZip(pieces: Piece[]) {
  try {
    const files = [{ name: t("stash.zip.listName"), blob: new Blob([piecesCsv(pieces)], { type: "text/csv;charset=utf-8" }) }];
    for (const piece of pieces) {
      const blob = piece.image ? await fileBlob(piece.image) : undefined;
      if (blob) files.push({ name: `${piece.title}.${blob.type.split("/")[1] || "bin"}`, blob });
    }
    const path = await saveZip(t("stash.zip.fileName"), files);
    notify(t("shell.file.saved", path.split("/").pop() ?? path));
  } catch (error) {
    fail(t("shell.sichernGingNicht", reason(error)));
  }
}

/** Checkout to a sample list: the pieces as a PDF, each with its picture, its values and its amount. */
async function exportPiecesPdf(pieces: Piece[], _choice?: string, format?: string) {
  const urls = new Map<string, string>();
  for (const piece of pieces) {
    const blob = piece.image ? await fileBlob(piece.image) : undefined;
    if (blob) urls.set(piece.id, URL.createObjectURL(blob));
  }
  const rows = pieces.map((piece) => ({
    id: piece.id,
    picture: urls.get(piece.id),
    heading: piece.title,
    lines: [t("stash.sampleList.line", piece.amount, piece.unit).trim(), piece.values.map(([, value]) => value).join(" · ")].filter(Boolean),
  }));
  const saved = await pdf(t("stash.sampleList.title"), <PrintedList title={t("stash.sampleList.title")} rows={rows} />, pageSize("portrait", format));
  urls.forEach((url) => URL.revokeObjectURL(url));
  if (saved) notify(t("shell.file.saved", saved.split("/").pop() ?? saved));
}

/** Checkout to an appliance list for the joiner: position, maker number, title, maker, group and amount, as a PDF and a CSV in the project's folder for the trades (the project folder when the scheme names none). */
async function placeApplianceList(pieces: Piece[], projectId?: string, format?: string) {
  if (!projectId) return;
  const head = [t("projects.appliances.position"), t("stash.role.makerNumber"), t("stash.role.title"), t("stash.role.maker"), t("stash.role.group"), t("projects.appliances.quantity")];
  const rows = pieces.map((piece, index) => [String(index + 1), piece.roles?.makerNumber ?? "", piece.title, piece.roles?.maker ?? "", piece.roles?.group ?? "", String(piece.amount)]);
  const title = t("projects.appliances.title");
  const pdf = await pdfBlob(
    <PrintedList
      title={title}
      rows={rows.map((row) => ({ id: row[0], heading: `${row[0]} · ${row[2]}`, lines: [[row[1], row[3], row[4]].filter(Boolean).join(" · "), `${head[5]}: ${row[5]}`].filter(Boolean) }))}
    />,
    pageSize("portrait", format),
  );
  const files = [new File([toCsv([head, ...rows])], `${title}.csv`, { type: "text/csv" })];
  if (pdf) files.unshift(new File([pdf], `${title}.pdf`, { type: "application/pdf" }));
  await addFiles(projectId, files, roleFolder("trades"));
}
