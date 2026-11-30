// Paper formats are data the app offers and processes, not tokens (#91): the DIN series and the American sizes, in millimetres, upright.
// The format and the turn are a setting; A4 is the default, and each export lays its sheet out on the chosen paper.
import type { MenuEntry } from "../chrome";
import { t } from "./texts";
import { settings } from "../areas/settings/model";

export const PAPERS = [
  { id: "a3", width: 297, height: 420 },
  { id: "a4", width: 210, height: 297 },
  { id: "a5", width: 148, height: 210 },
  { id: "a6", width: 105, height: 148 },
  { id: "letter", width: 216, height: 279 },
  { id: "legal", width: 216, height: 356 },
] as const;

/** "auto" lets each export keep the turn its content has (a letter stands, a moodboard lies). */
export const TURNS = ["auto", "portrait", "landscape"] as const;
export type Turn = "portrait" | "landscape";

const POINTS_PER_MM = 72 / 25.4;

/** The paper the setting names (A4 when it names none the app knows), in millimetres, turned the way the setting says or, with "auto", the way `natural` says. */
export function paperSize(natural: Turn, format?: string) {
  const { paper, paperTurn } = settings.get();
  const found = PAPERS.find((entry) => entry.id === (format ?? paper)) ?? PAPERS[1];
  const turn = paperTurn === "portrait" || paperTurn === "landscape" ? paperTurn : natural;
  const [short, long] = [Math.min(found.width, found.height), Math.max(found.width, found.height)];
  return turn === "portrait" ? { width: short, height: long } : { width: long, height: short };
}

/** The same as a CSS page size, e.g. "210mm 297mm". */
export const pageSize = (natural: Turn, format?: string) => {
  const { width, height } = paperSize(natural, format);
  return `${width}mm ${height}mm`;
};

/** The same in points, for sheets laid out in points. */
export const paperPoints = (natural: Turn, format?: string) => {
  const { width, height } = paperSize(natural, format);
  return { width: width * POINTS_PER_MM, height: height * POINTS_PER_MM };
};

/** The formats as menu entries, the one set in Settings ticked; `run` exports at the chosen format, for that export only. */
export const paperMenu = (run: (format: string) => void): MenuEntry[] =>
  PAPERS.map((paper) => ({ label: t(`settings.paper.${paper.id}`), checked: paper.id === settings.get().paper, run: () => run(paper.id) }));
