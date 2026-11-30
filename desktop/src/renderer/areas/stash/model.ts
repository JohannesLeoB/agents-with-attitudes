import type { Piece } from "../../core/checkout";
import { plainNumber, toCsv } from "../../core/csv";
import { readNumber } from "../../../shared/basics";
import {
  type PackFilter, type StashContent, type StashDataset, type StashItem, type StashPack, type StashResult, type ValueOrigin, stashAddDataset, stashAddItem, stashChangeDataset, stashDatasets, stashDeleteItem, stashHints,
  stashImport, stashItems, stashPacks, stashRemoveDataset, stashRestoreDataset, stashRestoreItem, stashSetImage, stashSetImageFile, stashSetPack, stashSetQuantity, stashSetValue, stashUndoStock, saveZip,
} from "../../core/bridge";
import { exportFile, fileBlob, type StoredFile } from "../../core/files";
import { fail, notify, reason, record } from "../../core/notices";
import { type ImportHints, type Mapping, guessMapping as guess, planImport as plan, typed } from "../../core/stash_import";
import { tidy } from "../../../shared/basics";
import { createStore, newId, onTop, patch, without } from "../../core/store";
import { locale, money, t, tn } from "../../core/texts";
import { shortDate } from "../../core/format";

export type { Mapping };
export { tidy };
export type FieldType = "text" | "number" | "price" | "link";
/** The Swift app's SourceRole, the one vocabulary for what a column is. */
export type Role =
  | "title" | "number" | "quantity" | "unit" | "group" | "subgroup" | "place" | "maker" | "model" | "makerNumber" | "barcode"
  | "material" | "color" | "photoSource" | "symbol" | "referenceLink" | "link" | "datasheet" | "image" | "minimum" | "tags"
  | "condition" | "confidence" | "counted" | "voltage" | "current" | "pitch" | "width" | "height" | "depth" | "length"
  | "electrical" | "dimensions" | "extra" | "skip";
/** A column is data. Table, editor, search, filters, export and checkout all read from it. */
export type Field = { id: string; name: string; type: FieldType; role?: Role; /** An Item property of the app's store: it keeps its name and role. */ fixed?: boolean };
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
  /** Where the values that came from a source came from, by field id. */
  origins: Record<string, ValueOrigin>;
  history: Change[];
};
/** A deleted entry, with the aside file that brings it back. */
export type Binned = Item & { aside: string };
export type Dataset = {
  id: string; name: string; pack: string; fields: Field[]; items: Item[]; bin: Binned[];
  /** What the area's pack adds: filters for the left lane, and the icon of a group by its name. */
  filters: PackFilter[]; symbols: Record<string, string>;
};
export type View = "table" | "list" | "tiles";

/** The packs to start an area from, as the bridge lists them. */
export let PACKS: { id: string; name: string }[] = [];
let packInfo: StashPack[] = [];
/** What the packs know about column headers, for guessing an import's mapping. */
let hints: ImportHints = { aliases: {}, price: [] };
/** The roles an area's columns can be given in the editor; "" is a column without a role. */
export const ROLES: [Role | "", string][] = [
  ["", t("stash.role.extra")],
  ...(["title", "maker", "group", "material", "color", "quantity", "minimum", "unit", "place"] as const).map((role): [Role, string] => [role, t("stash.role." + role)]),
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

/** A number with all its decimals, in the locale's notation. */
export const full = (value: number) => value.toLocaleString(locale, { maximumFractionDigits: 20 });

export function shown(field: Field, value: Value | undefined) {
  if (value === undefined || value === "") return "";
  if (typeof value !== "number") return value;
  if (field.type === "price") return money(value);
  return full(value);
}

/** What search looks at: the number of the entry and every value of every column. */
/** ItemStatus.allCases. */
export const STATUSES = ["draft", "active", "locked", "archived"];

export const haystack = (item: Item) => [item.id, ...Object.values(item.values).map(String)];

/** The stock of an entry as text: the count with all decimals and the unit as it is, none invented. */
export const stockText = (dataset: Dataset, item: Item) => {
  const have = number(dataset, item, "quantity");
  return have === undefined ? "" : [full(have), text(dataset, item, "unit")].filter(Boolean).join(" ");
};

export const guessMapping = (headers: string[], fields: Field[]) => guess(headers, fields, hints);

/** What an import would produce, without applying it. */
export const planImport = (dataset: Dataset, table: string[][], mapping: Mapping[], origin: string) =>
  plan(dataset.fields, table, mapping, origin);

const none: Dataset = { id: "", name: "", pack: "", fields: [], items: [], bin: [], filters: [], symbols: {} };

/** Whether an entry passes a filter of the area's pack: its role holds a value, or one of the words, or begins with one of them. */
export function passes(d: Dataset, item: Item, filter: PackFilter) {
  const field = byRole(d, filter.role as Role);
  const value = field ? item.values[field.id] : undefined;
  if (value === undefined || value === "") return false;
  const written = String(value);
  if (filter.values) return filter.values.includes(written.trim().toLowerCase());
  if (filter.begins) return filter.begins.some((start) => written.startsWith(start));
  return true;
}
/** The filters of the pack the area holds a column for; the others have nothing to look at. */
export const filtersOf = (d: Dataset) => d.filters.filter((f) => byRole(d, f.role as Role));

/** A source as a person reads it: a file of the app's import is named by its file. */
export const sourceText = (source: string) => (source.startsWith("datei/") ? t("stash.origin.file", source.slice(6)) : source);

/** The origin of one value: where from, since when, changed here after. */
export const originText = (field: Field, origin: ValueOrigin) =>
  [
    t("stash.origin.from", sourceText(origin.source), field.name),
    origin.since ? t("stash.origin.since", shortDate(origin.since)) : "",
    origin.changed ? t("stash.origin.changed") : "",
  ].filter(Boolean).join(" · ");

// The datasets come from the bridge: the Swift app's stores in the app, the sample world in a browser.
export const stash = createStore("stash-app", {
  datasets: [] as Dataset[],
  current: "",
  group: "all",
  /** The way each area shows its entries; an area not named here shows a table. */
  views: {} as Record<string, View>,
  cards: [] as string[],
  marked: [] as string[],
  sort: { field: "", down: false },
});
/** Set once the first read of the datasets has finished, whatever it found. Not kept between runs. */
export const stashLoaded = createStore("stash-loaded", { done: false }, false);
export type StashState = ReturnType<typeof stash.get>;

export const viewOf = (state: StashState, d: Dataset): View => state.views[d.id] ?? "table";

export const dataset = (state: StashState = stash.get()) =>
  state.datasets.find((d) => d.id === state.current) ?? state.datasets[0] ?? none;

const toItem = (item: StashItem): Item => ({
  id: item.id,
  values: item.values,
  origin: item.origin,
  image: item.image,
  imagePath: item.imagePath,
  status: item.status,
  origins: item.origins ?? {},
  history: item.stock.map((e) => ({
    at: e.at,
    text: [t("stash.app.stockChange", e.delta > 0 ? `+${e.delta}` : e.delta, e.after), e.who, e.text].filter(Boolean).join(" · "),
  })),
});

function toDataset(info: StashDataset, found: StashContent): Dataset {
  const own = packInfo.find((p) => info.packs.includes(p.id));
  return {
    id: info.id,
    name: info.name,
    pack: info.pack,
    filters: own?.filters ?? [],
    symbols: own?.symbols ?? {},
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
    packInfo = found;
    hints = known;
    const datasets = await Promise.all(list.map(loadDataset));
    stash.set((s) => ({ datasets, current: datasets.some((d) => d.id === s.current) ? s.current : (datasets[0]?.id ?? "") }));
  } catch (error) {
    fail(t("stash.app.readFailed", reason(error)));
  } finally {
    stashLoaded.set({ done: true });
  }
}

const refusal = (result: StashResult) => result.error && fail(t(result.error.key, ...result.error.args));

/** Waits for the writes, tells the user what was refused, and reads the dataset again. */
async function written<R extends StashResult>(datasetId: string, writes: Promise<R>[]): Promise<R[]> {
  // A write that fails outright is a refusal of its own, so the others still report what they did.
  const failed = (error: unknown) => ({ error: { key: "stash.app.writeFailed", args: [reason(error)] } }) as R;
  const results = await Promise.all(writes.map((write) => write.catch(failed)));
  results.forEach(refusal);
  results.forEach((r) => r.kept && notify(t("stash.field.textKept", r.kept.text, r.kept.field)));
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
  stash.set((s) => ({ cards: onTop(s.cards, id) }));
export const closeItem = (id: string) => stash.set((s) => ({ cards: without(s.cards, id) }));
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
  // A stock cannot be emptied: nothing is written.
  if (field.role === "quantity" && value === undefined) return;
  const before = stash.get().datasets.find((d) => d.id === datasetId)?.items.find((i) => i.id === itemId)?.values[field.id];
  void writeValue(datasetId, itemId, field, value, reason);
  // Every committed edit is one step in the area's undo line, without a notice; text typed into a number field is kept by the store elsewhere.
  if (before === value || (typeof value === "string" && (field.type === "number" || field.type === "price"))) return;
  record({
    undo: () => writeValue(datasetId, itemId, field, before),
    redo: () => writeValue(datasetId, itemId, field, value),
  });
}

function writeValue(datasetId: string, itemId: string, field: Field, value: Value | undefined, reason = "") {
  const counted = field.role === "quantity";
  // Text typed into a number field is no number: the number stays and the store keeps the text in its own field.
  const text = typeof value === "string" && (field.type === "number" || field.type === "price");
  if (counted && value === undefined) return Promise.resolve();
  const write = counted && !text
    ? stashSetQuantity(datasetId, Number(itemId), value as number, t("stash.history.me"), "", reason)
    : stashSetValue(datasetId, Number(itemId), field.id, value ?? null, field.name);
  if (!text) changeItem(datasetId, itemId, (item) => ({ ...item, values: value === undefined ? omit(item.values, field.id) : { ...item.values, [field.id]: value } }));
  return written(datasetId, [write]);
}

/** A new extra field on an entry: the name with no value yet. The field shows on every entry of the area. */
export function addField(datasetId: string, itemId: string, name: string) {
  void written(datasetId, [stashSetValue(datasetId, Number(itemId), `extra:${name}`, "")]);
}

/** Puts a photo on an entry, or none. The app keeps the old file, so one step of the undo line brings it back. */
export async function setImage(datasetId: string, itemId: string, file: File | undefined) {
  const [result] = await written(datasetId, [stashSetImage(datasetId, Number(itemId), file)]);
  const { was, now } = result ?? {};
  if (was === undefined || now === undefined || was === now) return;
  const put = (name: string) => written(datasetId, [stashSetImageFile(datasetId, Number(itemId), name)]);
  record({ undo: () => put(was), redo: () => put(now) });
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
  stash.set((s) => ({ cards: without(s.cards, ...removed), marked: without(s.marked, ...removed) }));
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
        stash.set((s) => ({ cards: without(s.cards, ...removed), marked: without(s.marked, ...removed) }));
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
    else {
      if (result.position !== result.was) notify(t("stash.item.restoredElsewhere", String(result.position), String(result.was)));
      if (result.unmoved?.length) notify(t("stash.item.filesNotMoved", String(result.position), result.unmoved.join(", ")));
    }
  }
  await written(datasetId, []);
}

/** Chooses the pack an area starts from (none with ""); the columns and filters of the pack follow. One step of the undo line. */
export function setPack(datasetId: string, pack: string) {
  const before = stash.get().datasets.find((d) => d.id === datasetId)?.pack ?? "";
  if (before === pack) return;
  const write = (to: string) => stashSetPack(datasetId, to).then(async (result) => (result.error ? void refusal(result) : void (await loadStash())));
  void write(pack);
  record({ undo: () => write(before), redo: () => write(pack) });
}

/** Renames an area or changes its columns. Returns what takes the change back with restoreDataset. */
export async function changeDataset(id: string, change: { name?: string; fields?: Field[] }) {
  const [result] = await written(id, [stashChangeDataset(id, change)]);
  return result?.aside;
}

/** Applies what planImport made: one new entry per row. Returns the positions made; deleting them takes the import back. */
export async function applyImport(id: string, made: ReturnType<typeof planImport>) {
  const rows = made.rows.map(({ id: at, values, origin }) => ({ id: at, values, origin }));
  const [result] = await written(id, [stashImport(id, made.fields, rows)]);
  return result?.positions ?? [];
}

/** Takes an import back: the entries it made go aside, and the aside files bring them back with restore. */
export async function takeBackImport(datasetId: string, positions: number[]) {
  const results = await Promise.all(positions.map((position) => stashDeleteItem(datasetId, position)));
  results.forEach(refusal);
  const gone = positions.map(String);
  stash.set((s) => ({ cards: without(s.cards, ...gone), marked: without(s.marked, ...gone) }));
  await written(datasetId, []);
  return results.flatMap((r) => (r.aside ? [r.aside] : []));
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
    datasets: [...s.datasets, { id, name, pack: packId, fields: [], items: [], bin: [], filters: [], symbols: {} }],
    current: id,
    group: "all",
    cards: [],
    marked: [],
  }));
  return stashAddDataset(id, packId, name).then(async (result) => {
    refusal(result);
    await loadStash();
    // The store gives the area its own id; open that one.
    if (result.dataset) stash.set({ current: result.dataset, group: "all", cards: [], marked: [] });
  });
}

export async function removeDataset(id: string) {
  const state = stash.get();
  const gone = state.datasets.find((d) => d.id === id);
  if (!gone) return;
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
    unit: text(d, item, "unit"),
    price,
    image: item.image?.id,
    roles: Object.fromEntries(
      d.fields.flatMap((f) => (f.role && item.values[f.id] !== undefined ? [[f.role, String(shown(f, item.values[f.id]))]] : [])).reverse(),
    ),
    values: d.fields
      .filter((f) => f.role !== "title" && f.role !== "quantity" && f.role !== "minimum" && item.values[f.id] !== undefined)
      .map((f): [string, string, string?] => [f.name, String(shown(f, item.values[f.id])), item.origins[f.id] ? originText(f, item.origins[f.id]) : undefined]),
    origin: `${d.name}${item.origin ? ` · ${sourceText(item.origin)}` : ""}`,
  };
}

/** Every column and extra field of the entries; numbers with all their decimals in the locale's notation. */
export const exportRows = (d: Dataset, items: Item[]) =>
  toCsv([
    d.fields.map((f) => f.name),
    ...items.map((i) => d.fields.map((f) => {
      const value = i.values[f.id];
      return typeof value === "number" ? plainNumber(value, locale) : (value ?? "");
    })),
  ]);

/** Takes the amount of each piece out of stock with a StockEntry per entry (reason project); an amount typed on the entry card comes in the same way.
 * Undo is StockEngine.undoLast for each entry that was booked, and for those only. Entries without a counted amount stay untouched. */
export async function takeFromStock(pieces: Piece[]) {
  const who = t("stash.history.me");
  const changes = stash.get().datasets.flatMap((d) => {
    const field = byRole(d, "quantity");
    return d.items.flatMap((item) => {
      const wanted = pieces.find((p) => p.id === `${d.id}/${item.id}`);
      const have = field && item.values[field.id];
      if (!wanted || typeof have !== "number" || !wanted.amount) return [];
      return [{ dataset: d.id, position: Number(item.id), target: tidy(have - wanted.amount) }];
    });
  });
  if (!changes.length) return void notify(t("stash.nichtsGezahltesDabei"));
  type Change = (typeof changes)[number];
  /** Runs one write per entry and returns the entries it booked: a refused write books nothing. */
  const run = async (list: Change[], write: (c: Change) => Promise<StashResult>) => {
    const done: Change[] = [];
    for (const id of new Set(list.map((c) => c.dataset))) {
      const own = list.filter((c) => c.dataset === id);
      const results = await written(id, own.map(write));
      own.forEach((c, at) => results[at] && !results[at].error && done.push(c));
    }
    return done;
  };
  const take = (list: Change[]) => run(list, (c) => stashSetQuantity(c.dataset, c.position, c.target, who, "", "project"));
  let booked = await take(changes);
  if (!booked.length) return;
  notify(
    t("stash.ausDemLagerEntnommen", booked.length),
    () => void run(booked, (c) => stashUndoStock(c.dataset, c.position, who, t("stash.history.undo"), t("stash.history.undoOf", "{1}"))),
    { redo: async () => void (booked = await take(booked)) },
  );
}

/** Takes the amount the user typed on an entry's card out of its stock: any number, decimals included. */
export function takeAmount(d: Dataset, item: Item, raw: string) {
  const amount = readNumber(raw, { kind: "guess" });
  if (amount === undefined) return void fail(t("stash.import.noNumber", raw.trim()));
  void takeFromStock([piece(d, item, amount)]);
}

/** Checkout to a list: the pieces as a CSV file, one column per value name. */
const piecesCsv = (pieces: Piece[]) => {
  const names = [...new Set(pieces.flatMap((p) => p.values.map(([name]) => name)))];
  const rows = pieces.map((p) => [p.title, p.amount, p.unit, ...names.map((name) => p.values.find(([n]) => n === name)?.[1] ?? ""), p.origin]);
  return toCsv([[t("stash.list.column.title"), t("stash.export.column.quantity"), t("stash.export.column.unit"), ...names, t("stash.fact.group.origin")], ...rows]);
};

export const exportPiecesCsv = (pieces: Piece[]) => void exportFile(t("stash.list.fileName"), piecesCsv(pieces));

/** Checkout to a zip: the list and the pieces' files in one archive, written into Downloads. */
export async function exportPiecesZip(pieces: Piece[]) {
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
