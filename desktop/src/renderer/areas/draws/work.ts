// The open kitchen work: its variants as stored in the work file, every change undoable and saved shortly after.
// Edits work on the stored JSON (see edits.ts), so fields this app does not know stay as they came.
import { useSyncExternalStore } from "react";
import { listWorks, readWork, saveWork, saveWorkNow, type WorkEntry } from "../../core/bridge";
import { notify } from "../../core/notices";
import { createStore } from "../../core/store";
import { t } from "../../core/texts";
import type { RawVariant } from "./edits";

export type Editor = "configurator" | "plan" | "draw" | "board" | "files" | "carcass" | "compare";
export type Selection = { zone: number; segment: number };

/** What the user chose, remembered across starts. */
export const view = createStore("draws", {
  work: "",
  letter: "",
  editor: "plan" as Editor,
  layout: "",
  /** The scale of the plan's flat views, 1:n; 0 lets the sheet choose the smallest that fits. */
  scale: 0,
  /** The paper of the plan, by the id of the template's formats; empty is the template's default. */
  format: "",
  selection: { zone: 0, segment: 0 } as Selection,
  carcassView: "iso" as "iso" | "front",
});

type Open = { works: WorkEntry[]; raws: RawVariant[]; past: RawVariant[][]; future: RawVariant[][]; note: string };
let open: Open = { works: [], raws: [], past: [], future: [], note: "" };
const listeners = new Set<() => void>();
const change = (next: Partial<Open>) => {
  open = { ...open, ...next };
  listeners.forEach((listener) => listener());
};
export const useWork = () =>
  useSyncExternalStore(
    (listener) => {
      listeners.add(listener);
      return () => void listeners.delete(listener);
    },
    () => open,
  );
export const workState = () => open;

const saveDelay = 400;
let pending: { timer: ReturnType<typeof setTimeout>; work: string; data: RawVariant[] } | undefined;

/** Writes a waiting change now, e.g. before another work opens or a PDF is made. */
export function flushWork() {
  if (!pending) return;
  clearTimeout(pending.timer);
  const { work, data } = pending;
  pending = undefined;
  saveWork(work, data).catch((error) => change({ note: String(error) }));
}

/** The window is going: a change that still waits for its timer is written now, before the page is gone. */
function flushOnClose() {
  if (!pending) return;
  clearTimeout(pending.timer);
  const { work, data } = pending;
  pending = undefined;
  if (!saveWorkNow(work, data)) void saveWork(work, data);
}
addEventListener("beforeunload", flushOnClose);
addEventListener("pagehide", flushOnClose);

function store(raws: RawVariant[]) {
  change({ raws });
  const work = view.get().work;
  if (!work) return;
  if (pending) clearTimeout(pending.timer);
  pending = { work, data: raws, timer: setTimeout(flushWork, saveDelay) };
}

export async function loadWorks() {
  try {
    const works = await listWorks();
    change({ works, note: "" });
    const chosen = works.find((w) => w.name === view.get().work)?.name ?? works[0]?.name;
    if (chosen) await openWork(chosen);
  } catch (error) {
    change({ note: String(error) });
  }
}

export async function openWork(name: string) {
  flushWork();
  try {
    const loaded = await readWork(name);
    const raws = Array.isArray(loaded) ? (loaded as RawVariant[]) : [];
    const letter = raws.some((r) => r.letter === view.get().letter) && view.get().work === name ? view.get().letter : String(raws[0]?.letter ?? "");
    view.set({ work: name, letter, selection: { zone: 0, segment: 0 } });
    change({ raws, past: [], future: [], note: "" });
  } catch (error) {
    change({ note: String(error) });
  }
}

/** The one way to change the open work: every change can be taken back with ⌘Z. */
export function apply(next: RawVariant[], selection?: Selection) {
  if (next === open.raws) return;
  change({ past: [...open.past, open.raws], future: [] });
  store(next);
  if (selection) view.set({ selection });
}

export function undoWork() {
  const previous = open.past[open.past.length - 1];
  if (!previous) return false;
  change({ past: open.past.slice(0, -1), future: [...open.future, open.raws] });
  store(previous);
  return true;
}

export function redoWork() {
  const next = open.future[open.future.length - 1];
  if (!next) return false;
  change({ past: [...open.past, open.raws], future: open.future.slice(0, -1) });
  store(next);
  return true;
}

const letters = Array.from({ length: 26 }, (_, index) => String.fromCharCode(65 + index));
const id = () => crypto.randomUUID().toUpperCase();

/** A new variant is a copy of the one on screen under the next free letter. */
export function addVariant() {
  const shown = open.raws.find((r) => r.letter === view.get().letter) ?? open.raws[0];
  const letter = letters.find((l) => !open.raws.some((r) => r.letter === l)) ?? String(open.raws.length + 1);
  const copy = shown ? structuredClone(shown) : { zones: [] };
  apply([...open.raws, { ...copy, id: id(), letter }]);
  view.set({ letter });
}

export function removeVariant(letter: string) {
  if (open.raws.length < 2) return;
  apply(open.raws.filter((r) => r.letter !== letter));
  if (view.get().letter === letter) view.set({ letter: String(open.raws[0]?.letter ?? "") });
  // One undo: the work's own stack, which ⌘Z and ⌘⇧Z in Draws use too.
  notify(t("draws.variant.removed", letter), undoWork, { own: true });
}

/** A work as a new one under the name "<name> copy"; the copy opens. */
export async function copyWork(name: string) {
  flushWork();
  let copy = t("draws.files.copyName", name);
  for (let n = 2; open.works.some((entry) => entry.name === copy); n++) copy = t("draws.files.copyName", name) + " " + n;
  const raws = (await readWork(name)) as RawVariant[];
  await saveWork(copy, raws);
  change({ works: [{ name: copy, modified: Date.now() }, ...open.works] });
  await openWork(copy);
}

/** Starts a work file with one empty variant; the name gets a number when it is taken. */
export async function newWork(base: string) {
  flushWork();
  let name = base;
  for (let n = 2; open.works.some((w) => w.name === name); n++) name = `${base} ${n}`;
  const first: RawVariant = { id: id(), letter: "A", stage: "planning", zones: [{ id: id(), name: "", segments: "", compartments: [], overrides: [] }], materials: {}, plinthLikeFront: true, sketch: { strokes: [], marks: [], inks: [] } };
  await saveWork(name, [first]);
  change({ works: [{ name, modified: Date.now() }, ...open.works] });
  await openWork(name);
}
