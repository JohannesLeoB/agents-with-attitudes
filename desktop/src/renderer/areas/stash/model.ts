import type { Piece } from "../../core/checkout";
import { toCsv } from "../../core/csv";
import {
  type StashContent, type StashDataset, type StashItem, type StashResult, stashAddDataset, stashAddItem, stashChangeDataset, stashDatasets, stashDeleteItem, stashHints,
  stashImport, stashItems, stashPacks, stashRemoveDataset, stashRestoreDataset, stashRestoreItem, stashSetImage, stashSetQuantity, stashSetValue, stashUndoStock,
} from "../../core/bridge";
import type { StoredFile } from "../../core/files";
import { fail, notify } from "../../core/notices";
import { type ImportHints, type Mapping, guessMapping as guess, planImport as plan, typed } from "../../core/stash_import";
import { createStore, newId, patch } from "../../core/store";
import { locale, money, t, tn } from "../../core/texts";

export type { Mapping };
export type FieldType = "text" | "number" | "price" | "link";
/** The Swift app's SourceRole, the one vocabulary for what a column is. */
export type Role =
  | "title" | "number" | "quantity" | "unit" | "group" | "subgroup" | "place" | "maker" | "model" | "makerNumber" | "barcode"
  | "material" | "color" | "photoSource" | "symbol" | "referenceLink" | "link" | "datasheet" | "image" | "minimum" | "tags"
  | "condition" | "confidence" | "counted" | "voltage" | "current" | "pitch" | "width" | "height" | "depth" | "length"
  | "electrical" | "dimensions" | "extra" | "skip";
/** A column is data. Table, editor, search, filters, export and checkout all read from it. */
export type Field = { id: string; name: string; type: FieldType; role?: Role };
export type Value = string | number;
export type Change = { at: string; text: string };
export type Item = {
  id: string;
  values: Record<string, Value>;
  /** Where the entry came from, kept as it came. */
  origin: string;
  image?: StoredFile;
  /** The photo's file in the Swift app's Images folder; only the app has it. */
  imagePath?: string;
  /** draft, active, locked or archived. */
  status?: string;
  history: Change[];
};
/** A deleted entry, with the aside file that brings it back. */
export type Binned = Item & { aside: string };
export type Dataset = { id: string; name: string; pack: string; fields: Field[]; items: Item[]; bin: Binned[] };
export type View = "table" | "list" | "tiles";

/** The packs to start an area from, as the bridge lists them. */
export let PACKS: { id: string; name: string }[] = [];
/** What the packs know about column headers, for guessing an import's mapping. */
let hints: ImportHints = { aliases: {}, price: [] };
/** The roles an area's columns can be given in the editor; "" is a column without a role. */
export const ROLES: [Role | "", string][] = [
  ["", t("stash.role.extra")],
  ...(["title", "maker", "group", "quantity", "minimum", "unit", "place"] as const).map((role): [Role, string] => [role, t("stash.role." + role)]),
];

export const byRole = (dataset: Dataset, role: Role) => dataset.fields.find((f) => f.role === role);
export const text = (dataset: Dataset, item: Item, role: Role) => {
  const field = byRole(dataset, role);
  return field ? String(item.values[field.id] ?? "") : "";
};
export const number = (dataset: Dataset, item: Item, role: Role): number | undefined => {
  const field = byRole(dataset, role);
  const value = field && item.values[field.id];
  return typeof value === "number" ? value : undefined;
};
export const isLow = (dataset: Dataset, item: Item) => {
  const amount = number(dataset, item, "quantity");
  const min = number(dataset, item, "minimum");
  return amount !== undefined && min !== undefined && amount < min;
};

export function shown(field: Field, value: Value | undefined) {
  if (value === undefined || value === "") return "";
  if (typeof value !== "number") return value;
  if (field.type === "price") return money(value);
  return value.toLocaleString(locale);
}

export const guessMapping = (headers: string[], fields: Field[]) => guess(headers, fields, hints);

/** What an import would produce, without applying it. */
export const planImport = (dataset: Dataset, table: string[][], mapping: Mapping[], origin: string) =>
  plan(dataset.fields, dataset.items, table, mapping, origin);

const none: Dataset = { id: "", name: "", pack: "", fields: [], items: [], bin: [] };

// The datasets come from the bridge: the Swift app's stores in the app, the sample world in a browser.
export const stash = createStore("stash-app", {
  datasets: [] as Dataset[],
  current: "",
  group: "all",
  view: "table" as View,
  cards: [] as string[],
  marked: [] as string[],
  sort: { field: "", down: false },
});
/** Set once the first read of the datasets has finished, whatever it found. Not kept between runs. */
export const stashLoaded = createStore("stash-loaded", { done: false }, false);
export type StashState = ReturnType<typeof stash.get>;

export const dataset = (state: StashState = stash.get()) =>
  state.datasets.find((d) => d.id === state.current) ?? state.datasets[0] ?? none;

const toItem = (item: StashItem): Item => ({
  id: item.id,
  values: item.values,
  origin: item.origin,
  image: item.image,
  imagePath: item.imagePath,
  status: item.status,
  history: item.stock.map((e) => ({
    at: e.at,
    text: [t("stash.app.stockChange", e.delta > 0 ? `+${e.delta}` : e.delta, e.after), e.who, e.text].filter(Boolean).join(" · "),
  })),
});

function toDataset(info: StashDataset, found: StashContent): Dataset {
  return {
    id: info.id,
    name: info.name,
    pack: info.pack,
    fields: found.fields as Field[],
    items: found.items.map(toItem),
    bin: (found.bin ?? []).map((b) => ({ ...toItem(b.item), aside: b.aside })),
  };
}

async function loadDataset(info: StashDataset): Promise<Dataset> {
  const found = await stashItems(info.id);
  if (found.unmapped.length) console.warn(info.id, found.unmapped);
  return toDataset(info, found);
}

/** Reads the Stash through the bridge: datasets with their items, the packs and what they know about headers. */
export async function loadStash() {
  try {
    const [list, found, known] = await Promise.all([stashDatasets(), stashPacks(), stashHints()]);
    PACKS = found.map((p) => ({ id: p.id, name: p.title }));
    hints = known;
    const datasets = await Promise.all(list.filter((d) => !d.folder).map(loadDataset));
    stash.set((s) => ({ datasets, current: datasets.some((d) => d.id === s.current) ? s.current : (datasets[0]?.id ?? "") }));
  } catch (error) {
    fail(t("stash.app.readFailed", String(error)));
  } finally {
    stashLoaded.set({ done: true });
  }
}

const refusal = (result: StashResult) => result.error && fail(t(result.error.key, ...result.error.args));

/** Waits for the writes, tells the user what was refused, and reads the dataset again. */
async function written<R extends StashResult>(datasetId: string, writes: Promise<R>[]): Promise<R[]> {
  let results: R[] = [];
  try {
    results = await Promise.all(writes);
    results.forEach(refusal);
  } catch (error) {
    fail(t("stash.app.writeFailed", String(error)));
  }
  const info = (await stashDatasets()).find((d) => d.id === datasetId);
  if (!info) {
    stash.set((s) => {
      const datasets = s.datasets.filter((d) => d.id !== datasetId);
      return { datasets, current: datasets.some((d) => d.id === s.current) ? s.current : (datasets[0]?.id ?? "") };
    });
    return results;
  }
  const fresh = await loadDataset(info);
  stash.set((s) => ({ datasets: patch(s.datasets, datasetId, fresh) }));
  return results;
}

export const openItem = (id: string) =>
  stash.set((s) => ({ cards: [...s.cards.filter((c) => c !== id), id] }));
export const closeItem = (id: string) => stash.set((s) => ({ cards: s.cards.filter((c) => c !== id) }));
export const toggleMark = (id: string) =>
  stash.set((s) => ({ marked: s.marked.includes(id) ? s.marked.filter((m) => m !== id) : [...s.marked, id] }));

const changeItem = (datasetId: string, itemId: string, change: (item: Item) => Item) =>
  stash.set((s) => ({
    datasets: s.datasets.map((d) =>
      d.id === datasetId ? { ...d, items: d.items.map((i) => (i.id === itemId ? change(i) : i)) } : d,
    ),
  }));

const omit = (values: Record<string, Value>, id: string) => Object.fromEntries(Object.entries(values).filter(([key]) => key !== id));

/** The stock goes through setQuantity (typed: a correction; the step buttons pass StockReason.of(delta)), every other value through setValue. The screen follows at once; the reload shows what was kept. */
export function setValue(datasetId: string, itemId: string, field: Field, raw: string, reason = "") {
  const value = typed(field, raw);
  const counted = field.role === "quantity";
  if (counted && typeof value !== "number") return;
  const write = counted
    ? stashSetQuantity(datasetId, Number(itemId), Math.round(value as number), t("stash.history.me"), "", reason)
    : stashSetValue(datasetId, Number(itemId), field.id, value ?? null);
  changeItem(datasetId, itemId, (item) => ({ ...item, values: value === undefined ? omit(item.values, field.id) : { ...item.values, [field.id]: value } }));
  void written(datasetId, [write]);
}

export function setImage(datasetId: string, itemId: string, file: File | undefined) {
  void written(datasetId, [stashSetImage(datasetId, Number(itemId), file)]);
}

/** ItemStore.add: a draft at the next position, with the group of the filter that is open. The new entry opens as a card. */
export async function addItem(title = "") {
  const d = dataset();
  const group = stash.get().group;
  const [result] = await written(d.id, [stashAddItem(d.id, title, group.startsWith("g:") ? { group: group.slice(2) } : {})]);
  if (result?.position !== undefined) openItem(String(result.position));
}

/** ItemStore.setStatus: draft, active, locked or archived; active needs a name. Only draft and archived entries can be deleted. */
export function setStatus(datasetId: string, itemId: string, status: string) {
  changeItem(datasetId, itemId, (item) => ({ ...item, status }));
  void written(datasetId, [stashSetValue(datasetId, Number(itemId), "statusRaw", status)]);
}

/** ItemStore.delete for each entry: the aside folder is the bin. One notice undoes them all with ItemStore.restore. */
export async function removeItems(ids: string[]) {
  const d = dataset();
  const gone = d.items.filter((i) => ids.includes(i.id));
  const results = await Promise.all(gone.map((i) => stashDeleteItem(d.id, Number(i.id))));
  const kept = gone.flatMap((item, at) => (results[at].aside ? [{ item, aside: results[at].aside! }] : []));
  results.forEach(refusal);
  const removed = kept.map((k) => k.item.id);
  stash.set((s) => ({ cards: s.cards.filter((c) => !removed.includes(c)), marked: s.marked.filter((c) => !removed.includes(c)) }));
  await written(d.id, []);
  if (!kept.length) return;
  const first = kept[0].item;
  let asides = kept.map((k) => k.aside);
  notify(
    kept.length === 1 ? t("stash.item.deleted", text(d, first, "title") || first.id) : tn("stash.deleted", kept.length),
    () => restore(d.id, asides),
    {
      redo: async () => {
        const again = await Promise.all(kept.map((k) => stashDeleteItem(d.id, Number(k.item.id))));
        again.forEach(refusal);
        asides = again.flatMap((r) => (r.aside ? [r.aside] : []));
        stash.set((s) => ({ cards: s.cards.filter((c) => !removed.includes(c)), marked: s.marked.filter((c) => !removed.includes(c)) }));
        await written(d.id, []);
      },
    },
  );
}

/** ItemStore.restore for aside files; an entry whose position was taken meanwhile comes back at a new one. */
export async function restore(datasetId: string, files: string[]) {
  const results = await Promise.all(files.map((file) => stashRestoreItem(datasetId, file)));
  for (const result of results) {
    if (result.error) refusal(result);
    else if (result.position !== result.was) notify(t("stash.item.restoredElsewhere", String(result.position), String(result.was)));
  }
  await written(datasetId, []);
}

/** Renames an area or changes its columns. Returns what takes the change back with restoreDataset. */
export async function changeDataset(id: string, change: { name?: string; fields?: Field[] }) {
  const [result] = await written(id, [stashChangeDataset(id, change)]);
  return result?.aside;
}

/** Applies what planImport made. Returns what takes the import back with restoreDataset. */
export async function applyImport(id: string, made: ReturnType<typeof planImport>) {
  const rows = made.rows.map(({ id: at, values, origin }) => ({ id: at, values, origin }));
  const [result] = await written(id, [stashImport(id, made.fields, rows)]);
  return result?.aside;
}

export async function restoreDataset(aside: string) {
  const known = new Set(stash.get().datasets.map((d) => d.id));
  const result = await stashRestoreDataset(aside);
  if (result.error) return void refusal(result);
  await loadStash();
  if (result.dataset && !known.has(result.dataset)) stash.set({ current: result.dataset, group: "all", cards: [], marked: [] });
}

/** The new area shows at once, so a caller can open it; the reload replaces it with what was kept, or removes it when refused. */
export function addDataset(packId: string, name: string) {
  const id = newId();
  stash.set((s) => ({
    datasets: [...s.datasets, { id, name, pack: packId, fields: [], items: [], bin: [] }],
    current: id,
    group: "all",
    cards: [],
    marked: [],
  }));
  void stashAddDataset(id, packId, name).then(async (result) => {
    refusal(result);
    await loadStash();
  });
}

export async function removeDataset(id: string) {
  const state = stash.get();
  const gone = state.datasets.find((d) => d.id === id);
  if (!gone || state.datasets.length < 2) return;
  const result = await stashRemoveDataset(id);
  if (result.error) return void refusal(result);
  await loadStash();
  stash.set((s) => ({ current: s.datasets[0]?.id ?? "", group: "all", cards: [], marked: [] }));
  let aside = result.aside;
  if (aside)
    notify(t("stash.bereichEntfernt", gone.name), () => restoreDataset(aside!), {
      redo: async () => {
        const again = await stashRemoveDataset(id);
        if (again.error) return void refusal(again);
        aside = again.aside;
        await loadStash();
        stash.set((s) => ({ current: s.datasets[0]?.id ?? "", group: "all", cards: [], marked: [] }));
      },
    });
}

export function piece(d: Dataset, item: Item, amount = 1): Piece {
  const priceField = d.fields.find((f) => f.type === "price");
  const price = priceField && typeof item.values[priceField.id] === "number" ? (item.values[priceField.id] as number) : undefined;
  return {
    id: `${d.id}/${item.id}`,
    title: text(d, item, "title") || t("stash.noTitle"),
    amount,
    unit: text(d, item, "unit") || t("stash.unit.Stk"),
    price,
    image: item.image?.id,
    values: d.fields
      .filter((f) => f.role !== "title" && f.role !== "quantity" && f.role !== "minimum" && item.values[f.id] !== undefined)
      .map((f) => [f.name, String(shown(f, item.values[f.id]))]),
    origin: `${d.name}${item.origin ? ` · ${item.origin}` : ""}`,
  };
}

export const exportRows = (d: Dataset, items: Item[]) =>
  toCsv([d.fields.map((f) => f.name), ...items.map((i) => d.fields.map((f) => i.values[f.id] ?? ""))]);

/** Takes pieces out of stock with a StockEntry per item (reason project); undo is StockEngine.undoLast for each of them. Entries without a counted amount stay untouched. */
export function takeFromStock(pieces: Piece[]) {
  const who = t("stash.history.me");
  const changes = stash.get().datasets.flatMap((d) => {
    const field = byRole(d, "quantity");
    return d.items.flatMap((item) => {
      const wanted = pieces.find((p) => p.id === `${d.id}/${item.id}`);
      const have = field && item.values[field.id];
      if (!wanted || typeof have !== "number" || !wanted.amount) return [];
      return [{ dataset: d.id, position: Number(item.id), target: have - wanted.amount }];
    });
  });
  if (!changes.length) return void notify(t("stash.nichtsGezahltesDabei"));
  const touched = [...new Set(changes.map((c) => c.dataset))];
  const run = (write: (c: (typeof changes)[number]) => Promise<StashResult>) =>
    Promise.all(touched.map((id) => written(id, changes.filter((c) => c.dataset === id).map(write))));
  void run((c) => stashSetQuantity(c.dataset, c.position, c.target, who, "", "project"));
  const take = () => run((c) => stashSetQuantity(c.dataset, c.position, c.target, who, "", "project"));
  notify(
    t("stash.ausDemLagerEntnommen", changes.length),
    () => run((c) => stashUndoStock(c.dataset, c.position, who, t("stash.history.undo"), t("stash.history.undoOf", "{1}"))),
    { redo: take },
  );
}
