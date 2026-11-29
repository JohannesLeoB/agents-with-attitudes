// The Stash in a plain browser: the same calls as desktop/src/main/stash.ts, run on the sample world in acceptance/world, kept in IndexedDB.
// Only the bridge imports this. Positions are the ids, a new entry is a draft, only draft and archived entries can be deleted,
// the default reason of a stock change is a correction, and an undo marks the entry it books back as reverted.
import { get, set } from "idb-keyval";
import packFile from "@resources/stash_packs.json";
import sample from "@world/sample_stash.csv?raw";
import type { StashDataset, StashField, StashItem, StashPack, StashPreset, StashResult, StashRow, StashStock } from "../bridge";
import { parseCsv } from "../csv";
import { keepFile, type StoredFile } from "../files";
import { guessMapping, type ImportHints, planImport } from "../stash_import";
import { language, t } from "../texts";

type RawPack = { id: string; name: string; en?: string; fields: (StashField & { en?: string })[] };
const named = (name: string, en?: string) => (language === "en" ? (en ?? name) : name);
const rawPacks = packFile.packs as RawPack[];
const localized = (pack: RawPack) => ({ id: pack.id, title: named(pack.name, pack.en), fields: pack.fields.map(({ en, ...field }) => ({ ...field, name: named(field.name, en) })) });

type Entry = StashStock & { reverted: boolean; isUndo: boolean };
type Row = Omit<StashItem, "stock"> & { image?: StoredFile; stock: Entry[] };
type Table = { id: string; name: string; pack: string; fields: StashField[]; items: Row[]; bin: { file: string; item: Row }[] };
type World = { tables: Table[]; asides: Record<string, Table> };

/** A refusal the way main/stash.ts reports it: a text key and its values. */
class Refusal extends Error {
  constructor(readonly key: string, readonly args: string[] = []) { super(key) }
}

const STATUSES = ["draft", "active", "locked", "archived"];
const BLOCKING = ["locked", "archived"];
const hints: ImportHints = { aliases: packFile.aliases, price: packFile.priceAliases };
const roleField = (table: Table, role: string) => table.fields.find((f) => f.role === role);
const highest = (table: Table) => table.items.reduce((max, item) => Math.max(max, Number(item.id)), 0);
const numbered = (list: Row[]) => list.sort((a, b) => Number(a.id) - Number(b.id));

/** The sample file is German, so its columns are matched against the German names and renamed afterwards. */
function seed(): World {
  const [headers, ...rows] = parseCsv(sample);
  const stock = rawPacks.find((p) => p.id === "stock")!;
  const fields = stock.fields.map(({ en, ...field }) => field);
  const plan = planImport(fields, [], rows, guessMapping(headers, fields, hints), t("stash.sample.origin"));
  const items = plan.rows.map((row, at): Row => ({ id: String(at + 1), values: row.values, origin: row.origin, status: "active", stock: [] }));
  const names = plan.fields.map((f) => ({ ...f, name: named(f.name, stock.fields.find((x) => x.id === f.id)?.en) }));
  return { tables: [{ id: "d1", name: t("estimate.stage.stock"), pack: "stock", fields: names, items, bin: [] }], asides: {} };
}

let loaded: Promise<World> | undefined;
const world = () => (loaded ??= get<World>("stash-world").then((kept) => kept ?? seed()));

/** Runs one change on the world and keeps it. A refusal comes back as a result, like the main process gives it. */
async function change<T extends object>(work: (w: World) => T | void): Promise<StashResult & Partial<T>> {
  const w = await world();
  try {
    const made = work(w);
    await set("stash-world", w);
    return (made ?? {}) as StashResult & Partial<T>;
  } catch (error) {
    if (error instanceof Refusal) return { error: { key: error.key, args: error.args } } as StashResult & Partial<T>;
    throw error;
  }
}

const tableOf = (w: World, id: string) => {
  const table = w.tables.find((x) => x.id === id);
  if (!table) throw new Error("no dataset " + id);
  return table;
};
const rowOf = (table: Table, position: number) => {
  const row = table.items.find((i) => i.id === String(position));
  if (!row) throw new Refusal("stash.error.positionGone", [String(position)]);
  return row;
};
const clean = ({ stock, ...row }: Row): StashItem => ({ ...row, stock: stock.map(({ reverted, isUndo, ...entry }) => entry) });

export const datasets = async (): Promise<StashDataset[]> =>
  (await world()).tables.map((d) => ({ id: d.id, name: d.name, pack: d.pack, packs: [d.pack], folder: false }));

export async function items(id: string) {
  const table = tableOf(await world(), id);
  return structuredClone({
    fields: table.fields,
    items: table.items.map(clean),
    unmapped: [] as string[],
    bin: table.bin.map((b) => ({ aside: b.file, item: clean(b.item) })),
  });
}

export const packs = async (): Promise<StashPack[]> =>
  rawPacks.map(localized).map((p) => ({ id: p.id, title: p.title, fields: p.fields.map((f) => ({ column: f.name, role: f.role ?? "" })) }));

export const importHints = async () => hints;

export const setValue = (datasetId: string, position: number, key: string, value: string | number | null) =>
  change((w) => {
    const table = tableOf(w, datasetId);
    const row = rowOf(table, position);
    if (key === "statusRaw") {
      const status = String(value ?? "");
      if (!STATUSES.includes(status)) throw new Refusal("stash.error.statusUnknown", [status]);
      // ItemStore.accepts: an item becomes active only with a name.
      const title = roleField(table, "title");
      if (status === "active" && !String((title && row.values[title.id]) ?? "").trim()) throw new Refusal("stash.item.nameRequired");
      row.status = status;
      return;
    }
    const field = table.fields.find((f) => f.id === key);
    if (!field) throw new Error("not writable: " + key);
    if (field.role === "quantity") throw new Error("quantity goes through setQuantity");
    if (value === null || value === "") delete row.values[key];
    else if (field.type === "number") {
      // NumberText.parse: a comma is a decimal point; the sample world does not know whole-number columns.
      const number = typeof value === "number" ? value : /^[-+]?(\d+([.,]\d*)?|[.,]\d+)$/.test(value.trim()) ? Number(value.trim().replace(",", ".")) : NaN;
      if (!Number.isFinite(number)) throw new Refusal("stash.error.fieldNumber", [key]);
      row.values[key] = number;
    } else row.values[key] = value;
  });

/** Moves an entry to `target` and books the StockEntry, the way StockEngine.apply does. */
function apply(table: Table, row: Row, now: number, target: number, entry: { who: string; text: string; reason: string; isUndo: boolean }) {
  if (target < 0) throw new Refusal("stash.error.belowZero", [row.id, `${now} ${String((roleField(table, "unit") && row.values[roleField(table, "unit")!.id]) ?? "")}`.trim()]);
  row.values[roleField(table, "quantity")!.id] = target;
  row.stock.unshift({ at: new Date().toISOString(), who: entry.who, text: entry.text, delta: target - now, after: target, reason: entry.reason, reverted: false, isUndo: entry.isUndo });
}

/** The entry's current count, refusing stock changes on locked and archived entries as StockEngine.check does. */
function counted(table: Table, row: Row) {
  if (BLOCKING.includes(row.status)) throw new Refusal("stash.error.stockLocked." + row.status, [row.id]);
  const field = roleField(table, "quantity");
  if (!field) throw new Error("no quantity column");
  const value = row.values[field.id];
  return typeof value === "number" ? value : 0;
}

export const setQuantity = (datasetId: string, position: number, target: number, who: string, text: string, reason: string) =>
  change((w) => {
    const table = tableOf(w, datasetId);
    const row = rowOf(table, position);
    if (!Number.isInteger(target) || target < 0) throw new Refusal("stash.error.negativeTarget");
    const now = counted(table, row);
    if (target === now) return;
    apply(table, row, now, target, { who, text, reason: reason || "correction", isUndo: false });
  });

export const undoStock = (datasetId: string, position: number, who: string, undo: string, undoOf: string) =>
  change((w) => {
    const table = tableOf(w, datasetId);
    const row = rowOf(table, position);
    const last = row.stock.find((e) => !e.reverted && !e.isUndo);
    if (!last) throw new Refusal("stash.error.nothingToUndo");
    const now = counted(table, row);
    apply(table, row, now, now - last.delta, { who, text: last.text ? undoOf.replace("{1}", last.text) : undo, reason: "correction", isUndo: true });
    last.reverted = true;
  });

/** ItemStore.add: the next position after the highest, status draft, the name and what the current filter holds. */
export const addItem = (datasetId: string, name: string, preset: StashPreset) =>
  change((w) => {
    const table = tableOf(w, datasetId);
    const position = highest(table) + 1;
    const values: Record<string, string | number> = {};
    for (const [role, value] of [["title", name], ["group", preset.group], ["subgroup", preset.subgroup], ["place", preset.place]] as const) {
      const field = roleField(table, role);
      if (field && value) values[field.id] = value;
    }
    table.items.push({ id: String(position), values, origin: t("stash.origin.manual"), status: "draft", stock: [] });
    return { position };
  });

/** ItemStore.delete: refuses unless the status allows it; the entry goes aside with its history. */
export const deleteItem = (datasetId: string, position: number) =>
  change((w) => {
    const table = tableOf(w, datasetId);
    const row = rowOf(table, position);
    if (row.status !== "draft" && row.status !== "archived") throw new Refusal("stash.error.deleteBlocked." + row.status, [row.id]);
    const aside = `pos_${position}_${new Date().toISOString()}`;
    table.items = table.items.filter((i) => i !== row);
    table.bin.unshift({ file: aside, item: row });
    return { aside };
  });

/** ItemStore.restore: the entry keeps its position, or gets the highest plus one when that is taken by now. */
export const restoreItem = (datasetId: string, asideFile: string) =>
  change((w) => {
    const table = tableOf(w, datasetId);
    const kept = table.bin.find((b) => b.file === asideFile);
    if (!kept) throw new Refusal("stash.item.unrestored");
    const was = Number(kept.item.id);
    const position = table.items.some((i) => i.id === kept.item.id) ? highest(table) + 1 : was;
    table.bin = table.bin.filter((b) => b !== kept);
    table.items = numbered([...table.items, { ...kept.item, id: String(position) }]);
    return { position, was };
  });

// What the main process does not offer yet: whole areas, columns, imports and photos. Each change keeps the area as it was, so one call undoes it.

const keep = (w: World, table: Table) => {
  const aside = crypto.randomUUID().slice(0, 8);
  w.asides[aside] = structuredClone(table);
  return aside;
};

export const addDataset = (id: string, pack: string, name: string) =>
  change((w) => {
    const made = rawPacks.find((p) => p.id === pack);
    if (!made) throw new Error("no pack " + pack);
    w.tables.push({ id, name, pack, fields: localized(made).fields, items: [], bin: [] });
    return { dataset: id };
  });

export const changeDataset = (id: string, next: { name?: string; fields?: StashField[] }) =>
  change((w) => {
    const table = tableOf(w, id);
    const aside = keep(w, table);
    Object.assign(table, next);
    return { aside };
  });

/** Applies a planned import: entries with a known position take the planned values, the others are added as active entries. */
export const importRows = (id: string, fields: StashField[], rows: StashRow[]) =>
  change((w) => {
    const table = tableOf(w, id);
    const aside = keep(w, table);
    table.fields = fields;
    for (const row of rows) {
      const known = table.items.find((i) => i.id === row.id);
      if (known) known.values = row.values;
      else table.items.push({ id: String(highest(table) + 1), values: row.values, origin: row.origin, status: "active", stock: [] });
    }
    return { aside };
  });

export const removeDataset = (id: string) =>
  change((w) => {
    const aside = keep(w, tableOf(w, id));
    w.tables = w.tables.filter((d) => d.id !== id);
    return { aside };
  });

export const restoreDataset = (aside: string) =>
  change((w) => {
    const table = w.asides[aside];
    if (!table) throw new Refusal("stash.item.unrestored");
    delete w.asides[aside];
    w.tables = w.tables.some((d) => d.id === table.id) ? w.tables.map((d) => (d.id === table.id ? table : d)) : [...w.tables, table];
    return { dataset: table.id };
  });

export async function setImage(datasetId: string, position: number, file: File | undefined) {
  const stored = file ? await keepFile(file) : undefined;
  return change((w) => {
    const row = rowOf(tableOf(w, datasetId), position);
    row.image = stored;
  });
}
