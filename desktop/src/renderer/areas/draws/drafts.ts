// Sketch and moodboard of a kitchen variant, kept in the app until their place in the work file is decided.
// Swift keeps both inside the variant in its own format; the work file is not touched here, so Swift still reads it.
import type { Piece } from "../../core/checkout";
import { type StoredFile } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, patch } from "../../core/store";
import { fillTemplate } from "../../core/format";
import { t } from "../../core/texts";
import setup from "@resources/draws_setup.json";

/** How sure a measure is. The dot on the dimension shows it. */
export type Origin = "measured" | "adopted" | "estimated";
export const ORIGINS: Origin[] = ["measured", "adopted", "estimated"];

export type Point = [x: number, y: number];
export type Layer = "existing" | "new" | "note" | "remove";
export const LAYERS: Layer[] = ["existing", "new", "remove", "note"];
export type Stroke = { id: string; layer: Layer; ink: string; width: number; points: [number, number, number][] };
export type Measure = { id: string; layer: Layer; a: Point; b: Point; value?: number; origin: Origin };
export type Sketch = {
  photo: (StoredFile & { width: number; height: number }) | null;
  opacity: number;
  strokes: Stroke[];
  measures: Measure[];
  /** Millimetres per sheet unit, once calibrated. */
  scale: number | null;
  vanishing: { on: boolean; a: Point; b: Point };
  hidden: Layer[];
};

export type BoardItem = { id: string; x: number; y: number; w: number; h: number; file?: string; text?: string; size?: number };
export type BoardPage = { id: string; items: BoardItem[] };
/** A piece in the collection folder of a moodboard, with the caption the company template made from its roles. */
export type Collected = Piece & { lines?: string[] };
export type Moodboard = { pages: BoardPage[]; page: number; tray: Collected[] };

/** The caption lines of a piece: the company's template (draws_setup.json, board.captionLines) filled from the piece's roles. */
export const captionOf = (piece: Piece) => (setup.board.captionLines as string[]).map((line) => fillTemplate(line, piece.roles ?? {})).filter(Boolean);

const emptySketch = (): Sketch => ({
  photo: null,
  opacity: 1,
  strokes: [],
  measures: [],
  scale: null,
  vanishing: { on: false, a: [-300, 600], b: [2300, 600] },
  hidden: [],
});
const emptyBoard = (): Moodboard => ({ pages: [{ id: "1", items: [] }], page: 0, tray: [] });
const blankSketch = emptySketch();
const blankBoard = emptyBoard();

/** `current` is "<work>/<letter>", set by the Draws area when a variant is shown; `title` names exports. */
export const drafts = createStore("drawsDrafts", {
  sketches: {} as Record<string, Sketch>,
  boards: {} as Record<string, Moodboard>,
  current: "",
  title: "",
  selected: null as string | null,
});

export const showDraft = (key: string, title: string) => drafts.set({ current: key, title, selected: null });

export const sketchOf = (state = drafts.get()) => state.sketches[state.current] ?? blankSketch;
export const boardOf = (state = drafts.get()) => state.boards[state.current] ?? blankBoard;
export const useSketch = () => sketchOf(drafts.use());
export const useBoard = () => boardOf(drafts.use());

type Kind = "sketches" | "boards";
type Step = { kind: Kind; key: string; data: unknown; tag?: string; at: number };
const history: Step[] = [];
const future: Step[] = [];

/** The one way to change a draft, so each change can be taken back. Changes with the same tag in quick succession count as one step. */
function edit<T>(kind: Kind, read: () => T, change: (data: T) => T, tag?: string) {
  const key = drafts.get().current;
  if (!key) return;
  const before = read();
  const next = change(before);
  if (next === before) return;
  const last = history[history.length - 1];
  const now = Date.now();
  if (tag && last?.tag === tag && last.key === key && now - last.at < 800) last.at = now;
  else {
    history.push({ kind, key, data: drafts.get()[kind][key], tag, at: now });
  }
  future.length = 0;
  drafts.set((s) => ({ [kind]: { ...s[kind], [key]: next } }));
}

export const editSketch = (change: (sketch: Sketch) => Sketch, tag?: string) => edit("sketches", () => sketchOf(), change, tag);
export const editBoard = (change: (board: Moodboard) => Moodboard, tag?: string) => edit("boards", () => boardOf(), change, tag);

/** Puts a step's data back and returns the step that undoes that again. */
function swap(step: Step): Step {
  const now = drafts.get()[step.kind][step.key];
  drafts.set((s) => {
    const kept = { ...s[step.kind] } as Record<string, unknown>;
    if (step.data === undefined) delete kept[step.key];
    else kept[step.key] = step.data;
    return { [step.kind]: kept, current: step.key };
  });
  return { ...step, data: now };
}

/** Takes back the last change to a sketch or moodboard; false when there is none. */
export function undoDraft() {
  const step = history.pop();
  if (!step) return false;
  future.push(swap(step));
  return true;
}

/** Does a taken-back change again; false when there is none. */
export function redoDraft() {
  const step = future.pop();
  if (!step) return false;
  history.push(swap(step));
  return true;
}

/** Moodboards that can take pieces, for checkout. */
export const boardChoices = () => Object.keys(drafts.get().boards).map((key) => ({ id: key, label: key.replace("/", " · ") }));

export function addToBoard(key: string, pieces: Piece[]) {
  const before = drafts.get().boards;
  const board = before[key] ?? emptyBoard();
  const after = { ...before, [key]: { ...board, tray: [...board.tray, ...pieces.map((p): Collected => ({ ...p, lines: captionOf(p) }))] } };
  drafts.set({ boards: after });
  return { undo: () => drafts.set({ boards: before }), redo: () => drafts.set({ boards: after }) };
}

export { patch };

/** Checkout to a board: the pieces become pictures on it, with a way back. */
export function addPiecesToBoard(pieces: Piece[], choice?: string) {
  if (!choice) return;
  const { undo, redo } = addToBoard(choice, pieces);
  notify(t("draws.checkout.board", choice.replace("/", " · ")), undo, { redo });
}
