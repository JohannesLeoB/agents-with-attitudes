import { jsPDF } from "jspdf";
import { exportFile } from "../../core/files";
import setup from "../../packs/draws_setup.json";
import { elevation, issues, quantities, topView } from "./kitchen";
import { type Kitchen, MATERIALS, PACK, type Work } from "./model";
import { bounds, type Shape } from "./shapes";

const SHEET = setup.sheet;
export type TitleValues = Record<string, string>;

function stroke(pdf: jsPDF, thick?: boolean, dash?: boolean) {
  pdf.setLineWidth(thick ? SHEET.thick : SHEET.thin);
  pdf.setLineDashPattern(dash ? [1.5, 1] : [], 0);
}

function draw(pdf: jsPDF, shapes: Shape[], scale: number, left: number, bottom: number) {
  const b = bounds(shapes);
  const X = (x: number) => left + (x - b.x) / scale;
  const Y = (y: number) => bottom - (y - b.y) / scale;
  pdf.setDrawColor(20, 20, 20).setTextColor(20, 20, 20);
  for (const s of shapes) {
    if (s.kind === "rect") {
      stroke(pdf, s.thick, s.dash);
      if (s.fill) pdf.setFillColor(s.fill);
      pdf.rect(X(s.x), Y(s.y + s.h), s.w / scale, s.h / scale, s.fill ? "FD" : "S");
    } else if (s.kind === "line") {
      stroke(pdf, s.thick, s.dash);
      pdf.line(X(s.x1), Y(s.y1), X(s.x2), Y(s.y2));
    } else if (s.kind === "text") {
      pdf.setFontSize(SHEET.textSize).text(s.text, X(s.x), Y(s.y), { align: "center", baseline: "middle" });
    } else {
      stroke(pdf);
      const [x1, y1, x2, y2] = s.vertical
        ? [X(s.at), Y(s.from), X(s.at), Y(s.to)]
        : [X(s.from), Y(s.at), X(s.to), Y(s.at)];
      pdf.line(x1, y1, x2, y2);
      pdf.line(x1 - 0.8, y1 + 0.8, x1 + 0.8, y1 - 0.8);
      pdf.line(x2 - 0.8, y2 + 0.8, x2 + 0.8, y2 - 0.8);
      pdf.setFontSize(SHEET.labelSize);
      const mid: [number, number] = [(x1 + x2) / 2, (y1 + y2) / 2];
      if (s.vertical) pdf.text(String(s.value), mid[0] - 0.8, mid[1], { align: "center", angle: 90 });
      else pdf.text(String(s.value), mid[0], mid[1] - 0.8, { align: "center" });
      const dot: [number, number] = s.vertical ? [mid[0] + 1.4, mid[1]] : [mid[0], mid[1] + 1.4];
      pdf.setFillColor(20, 20, 20);
      pdf.circle(dot[0], dot[1], 0.55, s.origin === "measured" ? "FD" : "S");
      if (s.origin === "adopted") pdf.circle(dot[0], dot[1], 0.22, "FD");
    }
  }
  stroke(pdf);
}

/** The largest scale step at which both views fit next to the title column. */
export function sheetScale(kitchen: Kitchen) {
  const front = bounds(elevation(kitchen));
  const top = bounds(topView(kitchen));
  const room = {
    w: SHEET.width - 2 * SHEET.margin - SHEET.column - SHEET.gap,
    h: SHEET.height - 2 * SHEET.margin - 18,
  };
  return (
    SHEET.scales.find((s) => Math.max(front.w, top.w) / s <= room.w && (front.h + top.h) / s <= room.h) ??
    SHEET.scales[SHEET.scales.length - 1]
  );
}

export function kitchenPdf(kitchen: Kitchen, values: TitleValues) {
  const pdf = new jsPDF({ orientation: "landscape", unit: "mm", format: "a3" });
  const scale = sheetScale(kitchen);
  const m = SHEET.margin;
  const front = elevation(kitchen);
  const top = topView(kitchen);
  const frontHeight = bounds(front).h / scale;
  pdf.setFontSize(SHEET.titleSize).text("Ansicht", m, m + 5);
  draw(pdf, front, scale, m, m + 8 + frontHeight);
  pdf.setFontSize(SHEET.titleSize).text("Draufsicht", m, m + frontHeight + 18);
  draw(pdf, top, scale, m, m + frontHeight + 22 + bounds(top).h / scale);

  const x = SHEET.width - m - SHEET.column;
  stroke(pdf, true);
  pdf.rect(m / 2, m / 2, SHEET.width - m, SHEET.height - m);
  pdf.line(x - SHEET.gap / 2, m / 2, x - SHEET.gap / 2, SHEET.height - m / 2);
  let y = m + 4;
  const line = (label: string, value: string) => {
    if (!value) return;
    pdf.setFontSize(SHEET.labelSize).setTextColor(110).text(label, x, y);
    pdf.setFontSize(SHEET.textSize + 1).setTextColor(20);
    const rows = pdf.splitTextToSize(value, SHEET.column - 2) as string[];
    pdf.text(rows, x, y + 4);
    y += 7 + rows.length * 3.6;
  };
  const material = (id: string) => MATERIALS.find((entry) => entry.id === id)?.name ?? id;
  const all: TitleValues = { ...values, massstab: `1:${scale}`, format: SHEET.format };
  for (const field of SHEET.fields as { label: string; source?: string; text?: string }[])
    line(field.label, field.text ?? all[field.source ?? ""] ?? "");
  line("Fronten", material(kitchen.materials.front));
  line("Korpus", material(kitchen.materials.carcass));
  line("Arbeitsplatte", material(kitchen.materials.worktop));
  line("Maße", "Punkt voll: gemessen. Mit Kern: übernommen. Ring: geschätzt. Alle Maße in mm.");
  line("Hinweis", PACK.note);
  return pdf;
}

export async function exportKitchen(work: Work, kitchen: Kitchen, values: TitleValues) {
  const variant = work.variants.find((v) => v.id === work.variant)!;
  const name = `${new Date().toISOString().slice(2, 10).replace(/-/g, "")}_${work.title}_Entwurf${variant.name}_${kitchen.stage}.pdf`;
  await exportFile(name, kitchenPdf(kitchen, values).output("blob"));
}

export const report = (kitchen: Kitchen) => ({ issues: issues(kitchen), quantities: quantities(kitchen) });
