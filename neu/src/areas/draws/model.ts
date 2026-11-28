import type { Piece } from "../../core/checkout";
import { dropFile, type StoredFile } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import setup from "../../packs/draws_setup.json";
import pack from "../../packs/kitchen.json";

/** How sure a measure is. The dot on the dimension shows it. */
export type Origin = "measured" | "adopted" | "estimated";
export const ORIGINS: [Origin, string][] = [
  ["measured", "Gemessen"],
  ["adopted", "Übernommen"],
  ["estimated", "Geschätzt"],
];

export type Mount = "floor" | "tall" | "wall";
export type CabinetType = {
  id: string;
  code: string;
  name: string;
  mount: Mount;
  depth: number;
  fronts: string;
  count?: number;
  appliance?: string;
};
export const PACK = pack;
export const TYPES = pack.types as CabinetType[];
export const WIDTHS = setup.widths;
export const MATERIALS = setup.materials;
export const typeOf = (id: string) => TYPES.find((t) => t.id === id) ?? TYPES[0];

export type Cabinet = { id: string; type: string; width: number; origin: Origin; count?: number };
export type Kitchen = {
  floor: Cabinet[];
  wall: Cabinet[];
  wallStart: number;
  wallLength: { value: number; origin: Origin } | null;
  materials: { front: string; carcass: string; worktop: string };
  stage: "Vorplanung" | "Vorabzug" | "Final";
};

export type Point = [x: number, y: number];
export type Layer = "existing" | "new" | "note" | "remove";
export const LAYERS: [Layer, string][] = [
  ["existing", "Bestand"],
  ["new", "Neu"],
  ["remove", "Entfernen"],
  ["note", "Notiz"],
];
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

export type BoardItem = {
  id: string;
  x: number;
  y: number;
  w: number;
  h: number;
  file?: string;
  text?: string;
  size?: number;
};
export type BoardPage = { id: string; items: BoardItem[] };
export type Moodboard = { pages: BoardPage[]; page: number; tray: Piece[] };

export type WorkKind = "kitchen" | "sketch" | "board";
export type Variant<T = unknown> = { id: string; name: string; data: T };
export type Work = {
  id: string;
  kind: WorkKind;
  title: string;
  projectId?: string;
  variants: Variant[];
  variant: string;
};

export const KINDS: Record<WorkKind, { name: string; icon: "configurator" | "sketch" | "board" }> = {
  kitchen: { name: "Küche", icon: "configurator" },
  sketch: { name: "Skizze", icon: "sketch" },
  board: { name: "Moodboard", icon: "board" },
};

export const cabinet = (type: string, width: number, origin: Origin = "estimated"): Cabinet => ({
  id: newId(),
  type,
  width,
  origin,
  count: typeOf(type).count,
});

/** The short form: "600s 900sp 600gs 600bo 600ks 600w". Unknown parts are reported, not guessed. */
export function parseShort(input: string): { cabinets: Cabinet[]; unknown: string[] } {
  const cabinets: Cabinet[] = [];
  const unknown: string[] = [];
  for (const word of input
    .trim()
    .split(/[\s,;+]+/)
    .filter(Boolean)) {
    const found = /^(\d{2,4})([a-zäöü]+)$/i.exec(word);
    const type = found && TYPES.find((t) => t.code === found[2].toLowerCase());
    if (found && type) cabinets.push(cabinet(type.id, Number(found[1]), "adopted"));
    else unknown.push(word);
  }
  return { cabinets, unknown };
}

export const emptyKitchen = (): Kitchen => ({
  floor: [],
  wall: [],
  wallStart: 0,
  wallLength: null,
  materials: { front: "oak-veneer", carcass: "melamine", worktop: "stone" },
  stage: "Vorplanung",
});
const sampleKitchen = (): Kitchen => ({
  ...emptyKitchen(),
  floor: parseShort("600h 600ks 600s 900sp 600gs 900kf 600s").cabinets,
  wall: parseShort("900w 900dh 600w 600wr").cabinets,
  wallStart: 1200,
  wallLength: { value: 4850, origin: "measured" },
});
const emptySketch = (): Sketch => ({
  photo: null,
  opacity: 1,
  strokes: [],
  measures: [],
  scale: null,
  vanishing: { on: false, a: [-300, 600], b: [2300, 600] },
  hidden: [],
});
const emptyBoard = (): Moodboard => ({ pages: [{ id: newId(), items: [] }], page: 0, tray: [] });

const fresh: Record<WorkKind, () => unknown> = { kitchen: emptyKitchen, sketch: emptySketch, board: emptyBoard };

const work = (id: string, kind: WorkKind, title: string, data: unknown, projectId?: string): Work => ({
  id,
  kind,
  title,
  projectId,
  variants: [{ id: "A", name: "A", data }],
  variant: "A",
});

export const draws = createStore("draws", {
  works: [
    work("w1", "kitchen", "Küche Huber", sampleKitchen(), "p1"),
    work("w2", "sketch", "Fensterzeile", emptySketch(), "p1"),
    work("w3", "board", "Materialbild", emptyBoard()),
  ],
  current: "w1",
  selected: null as string | null,
});
export type DrawsState = ReturnType<typeof draws.get>;

export const currentWork = (state: DrawsState = draws.get()) =>
  state.works.find((w) => w.id === state.current) ?? state.works[0];
export const dataOf = <T>(w: Work) => (w.variants.find((v) => v.id === w.variant) ?? w.variants[0]).data as T;

type Step = { work: string; variant: string; data: unknown; tag?: string; at: number };
const history: Step[] = [];

/**
 * The one way to change a drawing, so each change can be taken back.
 * Changes with the same tag in quick succession (dragging, typing) count as one step.
 */
export function edit<T>(change: (data: T) => T, tag?: string) {
  const w = currentWork();
  if (!w) return;
  const before = dataOf<T>(w);
  const next = change(before);
  if (next === before) return;
  const last = history[history.length - 1];
  const now = Date.now();
  if (tag && last?.tag === tag && last.work === w.id && now - last.at < 800) last.at = now;
  else {
    history.push({ work: w.id, variant: w.variant, data: before, tag, at: now });
    if (history.length > 100) history.shift();
  }
  put(w.id, w.variant, next);
}

const put = (workId: string, variantId: string, data: unknown) =>
  draws.set((s) => ({
    works: s.works.map((w) => (w.id === workId ? { ...w, variants: patch(w.variants, variantId, { data }) } : w)),
  }));

export function undoDraw() {
  const step = history.pop();
  if (!step) return false;
  draws.set((s) => ({ current: step.work, works: patch(s.works, step.work, { variant: step.variant }) }));
  put(step.work, step.variant, step.data);
  return true;
}

export const changeWork = (id: string, next: Partial<Work>) => draws.set((s) => ({ works: patch(s.works, id, next) }));
export const openWork = (id: string) => draws.set({ current: id, selected: null });

export function addWork(kind: WorkKind) {
  const count = draws.get().works.filter((w) => w.kind === kind).length + 1;
  const next = work(newId(), kind, `${KINDS[kind].name} ${count}`, fresh[kind]());
  draws.set((s) => ({ works: [...s.works, next], current: next.id, selected: null }));
}

export function removeWork(id: string) {
  const { works, current } = draws.get();
  const at = works.findIndex((w) => w.id === id);
  if (at < 0) return;
  const gone = works[at];
  const rest = works.filter((w) => w.id !== id);
  draws.set({ works: rest, current: current === id ? (rest[0]?.id ?? "") : current, selected: null });
  notify(`„${gone.title}“ entfernt`, () =>
    draws.set((s) => ({ works: [...s.works.slice(0, at), gone, ...s.works.slice(at)], current: id })),
  );
}

/** A variant is a saved state of the same file, copied from the one on screen. */
export function addVariant() {
  const w = currentWork();
  const letter =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZ".split("").find((l) => !w.variants.some((v) => v.name === l)) ??
    `${w.variants.length + 1}`;
  const next = { id: newId(), name: letter, data: structuredClone(dataOf(w)) };
  changeWork(w.id, { variants: [...w.variants, next], variant: next.id });
}

export function removeVariant(id: string) {
  const w = currentWork();
  if (w.variants.length < 2) return;
  const before = { variants: w.variants, variant: w.variant };
  const rest = w.variants.filter((v) => v.id !== id);
  changeWork(w.id, { variants: rest, variant: w.variant === id ? rest[0].id : w.variant });
  notify("Variante entfernt", () => changeWork(w.id, before));
}

export const releaseFile = (id: string) => void dropFile(id);
