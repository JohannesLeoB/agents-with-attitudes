import type { Piece } from "../../core/checkout";
import { parseCsv, parseNumber, toCsv } from "../../core/csv";
import { inApp, type StashDataset, type StashItem, type StashResult, stashDatasets, stashItems, stashAddItem, stashDeleteItem, stashPacks, stashRestoreItem, stashSetQuantity, stashSetValue, stashUndoStock } from "../../core/bridge";
import type { StoredFile } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import packFile from "@resources/stash_packs.json";
import sample from "@world/sample_stash.csv?raw";
import { language, locale, t, tn } from "../../core/texts";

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
  key?: string;
  image?: StoredFile;
  /** The photo's file in the Swift app's Images folder; only the app has it. */
  imagePath?: string;
  /** draft, active, locked or archived; only the Swift app's Stash has it. */
  status?: string;
  history: Change[];
};
export type Dataset = { id: string; name: string; pack: string; fields: Field[]; items: Item[]; bin: Item[] };
export type View = "table" | "list" | "tiles";

type RawPack = { id: string; name: string; en?: string; fields: (Field & { en?: string })[] };
const named = (name: string, en?: string) => (language === "en" ? (en ?? name) : name);
const localized = (pack: RawPack) => ({
  id: pack.id,
  name: named(pack.name, pack.en),
  fields: pack.fields.map(({ en, ...field }) => ({ ...field, name: named(field.name, en) })),
});

/** The packs to start an area from: the sample file in a browser, the packs of the Swift app in the app. */
export let PACKS = (inApp() ? [] : (packFile.packs as RawPack[]).map(localized)) as { id: string; name: string; fields: Field[] }[];
/** The roles an area's columns can be given in the editor; "" is a column without a role. */
export const ROLES: [Role | "", string][] = [
  ["", t("stash.role.extra")],
  ...(["title", "maker", "group", "quantity", "minimum", "unit", "place"] as const).map((role): [Role, string] => [role, t("stash.role." + role)]),
];
const ALIASES = packFile.aliases as Partial<Record<Role, string[]>>;
const PRICE_ALIASES = packFile.priceAliases;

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
  if (field.type === "price") return value.toLocaleString(locale, { style: "currency", currency: "EUR" });
  return value.toLocaleString(locale);
}

const typed = (field: Field, raw: string): Value | undefined => {
  const value = raw.trim();
  if (!value) return undefined;
  if (field.type === "number" || field.type === "price") return parseNumber(value) ?? value;
  return value;
};

export type Mapping = { header: string; field: string | "new" | "skip" };

export function guessMapping(headers: string[], fields: Field[]): Mapping[] {
  const used = new Set<string>();
  return headers.map((header) => {
    const name = header.trim().toLowerCase();
    const field = fields.find(
      (f) => !used.has(f.id) && (f.name.toLowerCase() === name || (f.role && ALIASES[f.role]?.includes(name)) || (f.type === "price" && PRICE_ALIASES.includes(name))),
    );
    if (field) used.add(field.id);
    return { header, field: field?.id ?? "new" };
  });
}

/**
 * Builds the dataset an import would produce without applying it.
 * Rows match existing entries by title and subtitle; empty cells never erase a value.
 */
export function planImport(dataset: Dataset, rows: string[][], mapping: Mapping[], origin: string) {
  const fields = [...dataset.fields];
  const columns = mapping.map((m) => {
    if (m.field === "skip") return undefined;
    const known = fields.find((f) => f.id === m.field);
    if (known) return known;
    const values = rows.map((r) => r[mapping.indexOf(m)]?.trim()).filter(Boolean);
    const numeric = values.length > 0 && values.every((v) => /^-?[\d.,]+\s*€?$/.test(v!));
    const field: Field = { id: newId(), name: m.header.trim() || t("stash.column.default"), type: numeric ? "number" : "text" };
    fields.push(field);
    return field;
  });
  const next: Dataset = { ...dataset, fields, items: [...dataset.items] };
  const keyOf = (item: Item) => [text(next, item, "title"), text(next, item, "maker")].join("\u0000").toLowerCase();
  const existing = new Map(next.items.map((item, index) => [item.key ?? keyOf(item), index]));
  let added = 0;
  let changed = 0;
  for (const row of rows) {
    const values: Record<string, Value> = {};
    columns.forEach((field, i) => {
      if (!field) return;
      const value = typed(field, row[i] ?? "");
      if (value !== undefined) values[field.id] = value;
    });
    if (!Object.keys(values).length) continue;
    const item: Item = { id: newId(), values, origin, history: [] };
    const key = keyOf(item);
    const at = text(next, item, "title") ? existing.get(key) : undefined;
    if (at === undefined) {
      existing.set(key, next.items.push({ ...item, key }) - 1);
      added++;
    } else {
      const old = next.items[at];
      const differs = Object.entries(values).filter(([id, v]) => old.values[id] !== v);
      if (!differs.length) continue;
      next.items[at] = {
        ...old,
        values: { ...old.values, ...values },
        history: [{ at: new Date().toISOString(), text: t("stash.ausAktualisiert", origin) }, ...old.history],
      };
      changed++;
    }
  }
  return { next, added, changed, columns: fields.length - dataset.fields.length };
}

function sampleDataset(): Dataset {
  const [headers, ...rows] = parseCsv(sample);
  // The sample file is German, so its columns are matched against the German names and renamed afterwards.
  const stock = (packFile.packs as RawPack[])[1];
  const empty: Dataset = { id: "d1", name: t("estimate.stage.stock"), pack: "stock", fields: stock.fields.map(({ en, ...field }) => field), items: [], bin: [] };
  const next = planImport(empty, rows, guessMapping(headers, empty.fields), t("stash.sample.origin")).next;
  return { ...next, fields: next.fields.map((f) => ({ ...f, name: named(f.name, stock.fields.find((x) => x.id === f.id)?.en) })) };
}

const none: Dataset = { id: "", name: "", pack: "", fields: [], items: [], bin: [] };

// In the app the datasets come from the Swift app's stores; the sample world never enters. Its own key keeps a browser's sample apart.
export const stash = createStore(inApp() ? "stash-app" : "stash", {
  datasets: inApp() ? [] : [sampleDataset()],
  current: "d1",
  group: "all",
  view: "table" as View,
  cards: [] as string[],
  marked: [] as string[],
  sort: { field: "", down: false },
});
export type StashState = ReturnType<typeof stash.get>;

export const dataset = (state: StashState = stash.get()) =>
  state.datasets.find((d) => d.id === state.current) ?? state.datasets[0] ?? none;

/** The app edits items (stock, values, status, adding, deleting); areas, import, photos and columns stay with the Swift app for now. */
const blocked = () => inApp() && (notify(t("stash.app.notYet")), true);

export const changeDataset = (id: string, next: Partial<Dataset>) => {
  if (!blocked()) stash.set((s) => ({ datasets: patch(s.datasets, id, next) }));
};

const toItem = (item: StashItem): Item => ({
  id: item.id,
  values: item.values,
  origin: item.origin,
  imagePath: item.imagePath,
  status: item.status,
  history: item.stock.map((e) => ({
    at: e.at,
    text: [t("stash.app.stockChange", e.delta > 0 ? `+${e.delta}` : e.delta, e.after), e.who, e.text].filter(Boolean).join(" · "),
  })),
});

async function loadDataset(info: StashDataset): Promise<Dataset> {
  const found = await stashItems(info.id);
  if (found.unmapped.length) console.warn(info.id, found.unmapped);
  return { id: info.id, name: info.name, pack: info.pack, fields: found.fields as Field[], items: found.items.map(toItem), bin: [] };
}

/** Reads the real Stash in the app: datasets with their items, and the packs. A browser keeps its sample. */
export async function loadStash() {
  if (!inApp()) return;
  try {
    const [list, found] = await Promise.all([stashDatasets(), stashPacks()]);
    PACKS = found.map((p) => ({
      id: p.id,
      name: p.title,
      fields: p.fields.map((f) => ({ id: f.column, name: f.column, type: "text" as const, role: f.role as Role })),
    }));
    const datasets = await Promise.all(list.filter((d) => !d.folder).map(loadDataset));
    stash.set((s) => ({ datasets, current: datasets.some((d) => d.id === s.current) ? s.current : (datasets[0]?.id ?? "") }));
  } catch (error) {
    notify(t("stash.app.readFailed", String(error)));
  }
}

async function written(datasetId: string, writes: Promise<StashResult>[]) {
  try {
    for (const result of await Promise.all(writes)) if (result.error) notify(t(result.error.key, ...result.error.args));
  } catch (error) {
    notify(t("stash.app.writeFailed", String(error)));
  }
  const info = (await stashDatasets()).find((d) => d.id === datasetId);
  if (!info) return;
  const fresh = await loadDataset(info);
  stash.set((s) => ({ datasets: patch(s.datasets, datasetId, fresh) }));
}

export const openItem = (id: string) =>
  stash.set((s) => ({ cards: [...s.cards.filter((c) => c !== id), id].slice(-6) }));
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

const logged = (item: Item, entry: string): Change[] =>
  [{ at: new Date().toISOString(), text: entry }, ...item.history].slice(0, 50);

export function setValue(datasetId: string, itemId: string, field: Field, raw: string) {
  const value = typed(field, raw);
  if (inApp()) {
    if (field.id === "quantity" && typeof value !== "number") return;
    const write =
      field.id === "quantity"
        ? stashSetQuantity(datasetId, Number(itemId), Math.round(value as number), t("stash.history.me"), "", "")
        : stashSetValue(datasetId, Number(itemId), field.id, value ?? null);
    changeItem(datasetId, itemId, (item) => ({ ...item, values: value === undefined ? omit(item.values, field.id) : { ...item.values, [field.id]: value } }));
    return void written(datasetId, [write]);
  }
  changeItem(datasetId, itemId, (item) => {
    const values = { ...item.values };
    if (value === undefined) delete values[field.id];
    else values[field.id] = value;
    const before = shown(field, item.values[field.id]) || "leer";
    return { ...item, values, history: logged(item, `${field.name}: ${before} → ${shown(field, value) || "leer"}`) };
  });
}

export function setImage(datasetId: string, itemId: string, image: StoredFile | undefined) {
  if (blocked()) return;
  changeItem(datasetId, itemId, (item) => ({ ...item, image }));
}

export function addItem(title = "") {
  const d = dataset();
  if (inApp()) return void addInApp(d, title);
  if (blocked()) return;
  const field = byRole(d, "title");
  const item: Item = {
    id: newId(),
    values: field && title ? { [field.id]: title } : {},
    origin: t("stash.origin.manual"),
    history: [],
  };
  changeDataset(d.id, { items: [item, ...d.items] });
  openItem(item.id);
}

/** ItemStore.add: a draft at the next position, with the group of the filter that is open. The new entry opens as a card. */
async function addInApp(d: Dataset, title: string) {
  const group = stash.get().group;
  const result = await stashAddItem(d.id, title, group.startsWith("g:") ? { group: group.slice(2) } : {});
  await written(d.id, [Promise.resolve(result)]);
  if (result.position !== undefined) openItem(String(result.position));
}

/** ItemStore.delete for each entry: the Swift app's aside folder is the bin. One notice undoes them all with ItemStore.restore. */
async function removeInApp(d: Dataset, ids: string[]) {
  const gone = d.items.filter((i) => ids.includes(i.id));
  const results = await Promise.all(gone.map((i) => stashDeleteItem(d.id, Number(i.id))));
  const kept = gone.flatMap((item, at) => (results[at].aside ? [{ item, aside: results[at].aside! }] : []));
  for (const result of results) if (result.error) notify(t(result.error.key, ...result.error.args));
  const removed = kept.map((k) => k.item.id);
  stash.set((s) => ({ cards: s.cards.filter((c) => !removed.includes(c)), marked: s.marked.filter((c) => !removed.includes(c)) }));
  await written(d.id, []);
  if (!kept.length) return;
  const first = kept[0].item;
  notify(
    kept.length === 1 ? t("stash.item.deleted", text(d, first, "title") || first.id) : tn("stash.deleted", kept.length),
    () => void restoreInApp(d.id, kept.map((k) => k.aside)),
  );
}

/** ItemStore.restore for aside files; an entry whose position was taken meanwhile comes back at a new one. */
async function restoreInApp(datasetId: string, files: string[]) {
  const results = await Promise.all(files.map((file) => stashRestoreItem(datasetId, file)));
  for (const result of results) {
    if (result.error) notify(t(result.error.key, ...result.error.args));
    else if (result.position !== result.was) notify(t("stash.item.restoredElsewhere", String(result.position), String(result.was)));
  }
  await written(datasetId, []);
}

/** ItemStore.setStatus: draft, active, locked or archived; active needs a name. Only draft and archived entries can be deleted. */
export function setStatus(datasetId: string, itemId: string, status: string) {
  changeItem(datasetId, itemId, (item) => ({ ...item, status }));
  void written(datasetId, [stashSetValue(datasetId, Number(itemId), "statusRaw", status)]);
}

/** Deleted entries go aside and keep their history. */
export function removeItems(ids: string[]) {
  const d = dataset();
  if (inApp()) return void removeInApp(d, ids);
  if (blocked()) return;
  const gone = d.items.filter((i) => ids.includes(i.id));
  if (!gone.length) return;
  const order = d.items.map((i) => i.id);
  changeDataset(d.id, { items: d.items.filter((i) => !ids.includes(i.id)), bin: [...gone, ...d.bin] });
  stash.set((s) => ({
    cards: s.cards.filter((c) => !ids.includes(c)),
    marked: s.marked.filter((m) => !ids.includes(m)),
  }));
  notify(tn("stash.deleted", gone.length), () => restore(d.id, ids, order));
}

export function restore(datasetId: string, ids: string[], order?: string[]) {
  stash.set((s) => ({
    datasets: s.datasets.map((d) => {
      if (d.id !== datasetId) return d;
      const back = d.bin.filter((i) => ids.includes(i.id));
      const items = [...d.items, ...back];
      if (order) items.sort((a, b) => order.indexOf(a.id) - order.indexOf(b.id));
      return { ...d, items, bin: d.bin.filter((i) => !ids.includes(i.id)) };
    }),
  }));
}

export function addDataset(packId: string, name: string) {
  if (blocked()) return;
  const pack = PACKS.find((p) => p.id === packId)!;
  const next: Dataset = {
    id: newId(),
    name,
    pack: packId,
    fields: pack.fields.map((f) => ({ ...f })),
    items: [],
    bin: [],
  };
  stash.set((s) => ({ datasets: [...s.datasets, next], current: next.id, group: "all", cards: [], marked: [] }));
}

export function removeDataset(id: string) {
  if (blocked()) return;
  const state = stash.get();
  const gone = state.datasets.find((d) => d.id === id);
  if (!gone || state.datasets.length < 2) return;
  const rest = state.datasets.filter((d) => d.id !== id);
  stash.set({ datasets: rest, current: rest[0].id, group: "all", cards: [], marked: [] });
  notify(t("stash.bereichEntfernt", gone.name), () =>
    stash.set((s) => ({ datasets: [...s.datasets, gone], current: gone.id })),
  );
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

/** Takes pieces out of stock; entries without a counted amount stay untouched. */
export function takeFromStock(pieces: Piece[]) {
  const before = stash.get().datasets;
  let taken = 0;
  const datasets = before.map((d) => {
    const field = byRole(d, "quantity");
    if (!field) return d;
    return {
      ...d,
      items: d.items.map((item) => {
        const wanted = pieces.find((p) => p.id === `${d.id}/${item.id}`);
        const have = item.values[field.id];
        if (!wanted || typeof have !== "number") return item;
        taken++;
        return {
          ...item,
          values: { ...item.values, [field.id]: have - wanted.amount },
          history: logged(item, t("stash.history.taken", wanted.amount, wanted.unit)),
        };
      }),
    };
  });
  if (!taken) return void notify(t("stash.nichtsGezahltesDabei"));
  if (inApp()) return void takeInApp(before, pieces);
  stash.set({ datasets });
  notify(t("stash.ausDemLagerEntnommen", taken), () => stash.set({ datasets: before }));
}

export const exportRows = (d: Dataset, items: Item[]) =>
  toCsv([d.fields.map((f) => f.name), ...items.map((i) => d.fields.map((f) => i.values[f.id] ?? ""))]);

/** The stock goes down in the Swift app's store, with a StockEntry per item; undo is StockEngine.undoLast for each of them. */
function takeInApp(before: Dataset[], pieces: Piece[]) {
  const who = t("stash.history.me");
  const changes = before.flatMap((d) => {
    const field = byRole(d, "quantity");
    return d.items.flatMap((item) => {
      const wanted = pieces.find((p) => p.id === `${d.id}/${item.id}`);
      const have = field && item.values[field.id];
      if (!wanted || typeof have !== "number" || !wanted.amount) return [];
      return [{ dataset: d.id, position: Number(item.id), target: have - wanted.amount }];
    });
  });
  const touched = [...new Set(changes.map((c) => c.dataset))];
  const run = (write: (c: (typeof changes)[number]) => Promise<StashResult>) =>
    Promise.all(touched.map((id) => written(id, changes.filter((c) => c.dataset === id).map(write))));
  void run((c) => stashSetQuantity(c.dataset, c.position, c.target, who, "", "project"));
  notify(t("stash.ausDemLagerEntnommen", changes.length), () =>
    void run((c) => stashUndoStock(c.dataset, c.position, who, t("stash.history.undo"), t("stash.history.undoOf", "{1}"))),
  );
}
