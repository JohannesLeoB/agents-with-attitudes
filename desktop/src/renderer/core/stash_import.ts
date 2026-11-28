// Planning an import into a Stash area: pure functions over data, used by the area (to preview) and by the sample adapter (to read its CSV).
import { parseNumber } from "./csv";
import { newId } from "./store";
import { t } from "./texts";

export type ColumnType = "text" | "number" | "price" | "link";
export type Column = { id: string; name: string; type: ColumnType; role?: string };
export type Value = string | number;
/** An entry as an import sees it. An id of "" is an entry that does not exist yet. */
export type Row = { id: string; values: Record<string, Value>; origin: string };
export type Mapping = { header: string; field: string | "new" | "skip" };
/** What a pack knows about column headers: the names that stand for a role, and for a price. */
export type ImportHints = { aliases: Partial<Record<string, string[]>>; price: string[] };

export const typed = (column: Column, raw: string): Value | undefined => {
  const value = raw.trim();
  if (!value) return undefined;
  if (column.type === "number" || column.type === "price") return parseNumber(value) ?? value;
  return value;
};

export function guessMapping(headers: string[], columns: Column[], hints: ImportHints): Mapping[] {
  const used = new Set<string>();
  return headers.map((header) => {
    const name = header.trim().toLowerCase();
    const column = columns.find(
      (c) => !used.has(c.id) && (c.name.toLowerCase() === name || (c.role && hints.aliases[c.role]?.includes(name)) || (c.type === "price" && hints.price.includes(name))),
    );
    if (column) used.add(column.id);
    return { header, field: column?.id ?? "new" };
  });
}

/**
 * Builds the columns and entries an import would produce without applying it.
 * Rows match existing entries by title and maker; empty cells never erase a value.
 */
export function planImport<R extends Row>(columns: Column[], rows: R[], table: string[][], mapping: Mapping[], origin: string) {
  const fields = [...columns];
  const targets = mapping.map((m) => {
    if (m.field === "skip") return undefined;
    const known = fields.find((f) => f.id === m.field);
    if (known) return known;
    const values = table.map((r) => r[mapping.indexOf(m)]?.trim()).filter(Boolean);
    const numeric = values.length > 0 && values.every((v) => /^-?[\d.,]+\s*€?$/.test(v!));
    const field: Column = { id: newId(), name: m.header.trim() || t("stash.column.default"), type: numeric ? "number" : "text" };
    fields.push(field);
    return field;
  });
  const next: (R | Row)[] = [...rows];
  const textOf = (row: Row, role: string) => {
    const column = fields.find((f) => f.role === role);
    return column ? String(row.values[column.id] ?? "") : "";
  };
  const keyOf = (row: Row) => [textOf(row, "title"), textOf(row, "maker")].join("\u0000").toLowerCase();
  const existing = new Map(next.map((row, index) => [keyOf(row), index]));
  let added = 0;
  let changed = 0;
  for (const cells of table) {
    const values: Record<string, Value> = {};
    targets.forEach((field, i) => {
      if (!field) return;
      const value = typed(field, cells[i] ?? "");
      if (value !== undefined) values[field.id] = value;
    });
    if (!Object.keys(values).length) continue;
    const row: Row = { id: "", values, origin };
    const key = keyOf(row);
    const at = textOf(row, "title") ? existing.get(key) : undefined;
    if (at === undefined) {
      existing.set(key, next.push(row) - 1);
      added++;
    } else {
      const old = next[at];
      if (!Object.entries(values).some(([id, v]) => old.values[id] !== v)) continue;
      next[at] = { ...old, values: { ...old.values, ...values } };
      changed++;
    }
  }
  return { fields, rows: next, added, changed, columns: fields.length - columns.length };
}
