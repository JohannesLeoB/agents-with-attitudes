import type { Piece } from "../../core/checkout";
import { parseCsv, parseNumber, toCsv } from "../../core/csv";
import type { StoredFile } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import packs from "@resources/stash_packs.json";
import sample from "@world/sample_stash.csv?raw";
import { t } from "../../core/texts";

export type FieldType = "text" | "number" | "price" | "link";
export type Role = "title" | "subtitle" | "group" | "amount" | "min" | "unit" | "place" | "price";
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
  history: Change[];
};
export type Dataset = { id: string; name: string; pack: string; fields: Field[]; items: Item[]; bin: Item[] };
export type View = "table" | "list" | "tiles";

export const PACKS = packs as { id: string; name: string; fields: Field[] }[];
export const ROLES: [Role | "", string][] = [
  ["", "Frei"],
  ["title", "Bezeichnung"],
  ["subtitle", "Zweite Zeile"],
  ["group", "Gruppe"],
  ["amount", "Bestand"],
  ["min", "Mindestbestand"],
  ["unit", "Einheit"],
  ["place", "Ort"],
  ["price", "Preis"],
];
const ALIASES: Partial<Record<Role, string[]>> = {
  title: ["bezeichnung", "name", "titel", "artikel", "title"],
  subtitle: ["hersteller", "marke", "firma", "brand"],
  group: ["gruppe", "kategorie", "art", "category", "type"],
  amount: ["bestand", "menge", "anzahl", "qty"],
  min: ["mindestbestand", "min", "meldebestand"],
  unit: ["einheit", "me", "unit"],
  place: ["ort", "lagerort", "fach", "location"],
  price: ["preis", "ek", "einzelpreis", "price", "vk"],
};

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
  const amount = number(dataset, item, "amount");
  const min = number(dataset, item, "min");
  return amount !== undefined && min !== undefined && amount < min;
};

export function shown(field: Field, value: Value | undefined) {
  if (value === undefined || value === "") return "";
  if (typeof value !== "number") return value;
  if (field.type === "price") return value.toLocaleString("de-DE", { style: "currency", currency: "EUR" });
  return value.toLocaleString("de-DE");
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
      (f) => !used.has(f.id) && (f.name.toLowerCase() === name || (f.role && ALIASES[f.role]?.includes(name))),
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
    const field: Field = { id: newId(), name: m.header.trim() || "Spalte", type: numeric ? "number" : "text" };
    fields.push(field);
    return field;
  });
  const next: Dataset = { ...dataset, fields, items: [...dataset.items] };
  const keyOf = (item: Item) => [text(next, item, "title"), text(next, item, "subtitle")].join("\u0000").toLowerCase();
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
  const empty: Dataset = { id: "d1", name: t("estimate.stage.stock"), pack: "stock", fields: PACKS[1].fields, items: [], bin: [] };
  return planImport(empty, rows, guessMapping(headers, empty.fields), "Beispiel").next;
}

export const stash = createStore("stash", {
  datasets: [sampleDataset()],
  current: "d1",
  group: "all",
  view: "table" as View,
  cards: [] as string[],
  marked: [] as string[],
  sort: { field: "", down: false },
});
export type StashState = ReturnType<typeof stash.get>;

export const dataset = (state: StashState = stash.get()) =>
  state.datasets.find((d) => d.id === state.current) ?? state.datasets[0];

export const changeDataset = (id: string, next: Partial<Dataset>) =>
  stash.set((s) => ({ datasets: patch(s.datasets, id, next) }));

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

const logged = (item: Item, entry: string): Change[] =>
  [{ at: new Date().toISOString(), text: entry }, ...item.history].slice(0, 50);

export function setValue(datasetId: string, itemId: string, field: Field, raw: string) {
  const value = typed(field, raw);
  changeItem(datasetId, itemId, (item) => {
    const values = { ...item.values };
    if (value === undefined) delete values[field.id];
    else values[field.id] = value;
    const before = shown(field, item.values[field.id]) || "leer";
    return { ...item, values, history: logged(item, `${field.name}: ${before} → ${shown(field, value) || "leer"}`) };
  });
}

export function setImage(datasetId: string, itemId: string, image: StoredFile | undefined) {
  changeItem(datasetId, itemId, (item) => ({ ...item, image }));
}

export function addItem(title = "") {
  const d = dataset();
  const field = byRole(d, "title");
  const item: Item = {
    id: newId(),
    values: field && title ? { [field.id]: title } : {},
    origin: "Von Hand",
    history: [],
  };
  changeDataset(d.id, { items: [item, ...d.items] });
  openItem(item.id);
}

/** Deleted entries go aside and keep their history. */
export function removeItems(ids: string[]) {
  const d = dataset();
  const gone = d.items.filter((i) => ids.includes(i.id));
  if (!gone.length) return;
  const order = d.items.map((i) => i.id);
  changeDataset(d.id, { items: d.items.filter((i) => !ids.includes(i.id)), bin: [...gone, ...d.bin] });
  stash.set((s) => ({
    cards: s.cards.filter((c) => !ids.includes(c)),
    marked: s.marked.filter((m) => !ids.includes(m)),
  }));
  notify(gone.length === 1 ? "Eintrag gelöscht" : `${gone.length} Einträge gelöscht`, () => restore(d.id, ids, order));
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
  const price = number(d, item, "price");
  return {
    id: `${d.id}/${item.id}`,
    title: text(d, item, "title") || "Ohne Bezeichnung",
    amount,
    unit: text(d, item, "unit") || "Stk",
    price,
    image: item.image?.id,
    values: d.fields
      .filter((f) => f.role !== "title" && f.role !== "amount" && f.role !== "min" && item.values[f.id] !== undefined)
      .map((f) => [f.name, String(shown(f, item.values[f.id]))]),
    origin: `${d.name}${item.origin ? ` · ${item.origin}` : ""}`,
  };
}

/** Takes pieces out of stock; entries without a counted amount stay untouched. */
export function takeFromStock(pieces: Piece[]) {
  const before = stash.get().datasets;
  let taken = 0;
  const datasets = before.map((d) => {
    const field = byRole(d, "amount");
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
          history: logged(item, `Entnommen: ${wanted.amount} ${wanted.unit}`),
        };
      }),
    };
  });
  if (!taken) return void notify(t("stash.nichtsGezahltesDabei"));
  stash.set({ datasets });
  notify(t("stash.ausDemLagerEntnommen", taken), () => stash.set({ datasets: before }));
}

export const exportRows = (d: Dataset, items: Item[]) =>
  toCsv([d.fields.map((f) => f.name), ...items.map((i) => d.fields.map((f) => i.values[f.id] ?? ""))]);
