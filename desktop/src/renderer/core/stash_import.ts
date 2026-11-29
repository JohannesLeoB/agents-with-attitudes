// Planning an import into a Stash area: pure functions over data, used by the area (to preview) and by the sample adapter (to read its CSV).
import { readNumber } from "../../shared/basics";
import { newId } from "./store";
import { t } from "./texts";

export type ColumnType = "text" | "number" | "price" | "link";
export type Column = { id: string; name: string; type: ColumnType; role?: string };
export type Value = string | number;
/** An entry as an import sees it. An id of "" is an entry that does not exist yet. */
export type Row = { id: string; values: Record<string, Value>; origin: string };
export type Mapping = { header: string; field: string | "new" | "skip"; /** The type of a new column; text unless the user picks another. */ type?: ColumnType };
/** What a pack knows about column headers: the names that stand for a role, and for a price. */
export type ImportHints = { aliases: Partial<Record<string, string[]>>; price: string[] };

/** A value typed into a field. A number column keeps text that is no number as text; the store refuses it there. */
export const typed = (column: Column, raw: string): Value | undefined => {
  const value = raw.trim();
  if (!value) return undefined;
  if (column.type === "number" || column.type === "price") return readNumber(value, { kind: "guess" }) ?? value;
  return value;
};

/** A cell of an import: text keeps its characters as they came, a number column takes only what is a number. */
const cell = (column: Column, raw: string): { value?: Value; unreadable?: string } => {
  if (!raw.trim()) return {};
  if (column.type === "number" || column.type === "price") {
    const number = readNumber(raw, { kind: "guess" });
    return number === undefined ? { unreadable: raw } : { value: number };
  }
  return { value: raw };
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
 * Every row becomes its own entry; nothing is merged and nothing is matched against what is there.
 * A cell that is no number in a number column is left out of it and kept as typed in an extra column named after the source column.
 */
export function planImport(columns: Column[], table: string[][], mapping: Mapping[], origin: string) {
  const fields = [...columns];
  const names = new Set(fields.map((f) => f.name.toLowerCase()));
  const unique = (name: string) => {
    let next = name;
    for (let i = 2; names.has(next.toLowerCase()); i++) next = `${name} ${i}`;
    names.add(next.toLowerCase());
    return next;
  };
  const targets = mapping.map((m) => {
    if (m.field === "skip") return undefined;
    const known = fields.find((f) => f.id === m.field);
    if (known) return known;
    const field: Column = { id: newId(), name: unique(m.header.trim() || t("stash.column.default")), type: m.type ?? "text" };
    fields.push(field);
    return field;
  });
  const originals = new Map<Column, Column>();
  const originalOf = (target: Column, header: string) => {
    let kept = originals.get(target);
    if (!kept) {
      kept = { id: newId(), name: unique(t("stash.import.original", header.trim() || target.name)), type: "text" };
      originals.set(target, kept);
      fields.push(kept);
    }
    return kept;
  };
  const rows: Row[] = [];
  let unreadable = 0;
  for (const cells of table) {
    const values: Record<string, Value> = {};
    targets.forEach((field, i) => {
      if (!field) return;
      const read = cell(field, cells[i] ?? "");
      if (read.value !== undefined) values[field.id] = read.value;
      if (read.unreadable !== undefined) {
        values[originalOf(field, mapping[i].header).id] = read.unreadable;
        unreadable++;
      }
    });
    if (Object.keys(values).length) rows.push({ id: "", values, origin });
  }
  return { fields, rows, added: rows.length, columns: fields.length - columns.length, unreadable };
}
