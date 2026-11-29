/** Reads CSV with quotes; the separator is whichever of ; , tab appears most in the first line. */
export function parseCsv(text: string): string[][] {
  const body = text.replace(/^﻿/, "");
  const head = body.slice(0, body.indexOf("\n") + 1 || body.length);
  const separator = [";", ",", "\t"].sort((a, b) => head.split(b).length - head.split(a).length)[0];
  const rows: string[][] = [];
  let row: string[] = [];
  let cell = "";
  let quoted = false;
  for (let i = 0; i < body.length; i++) {
    const c = body[i];
    if (quoted) {
      if (c !== '"') cell += c;
      else if (body[i + 1] === '"') cell += body[++i];
      else quoted = false;
    } else if (c === '"' && !cell) quoted = true;
    else if (c === separator) {
      row.push(cell);
      cell = "";
    } else if (c === "\n" || c === "\r") {
      if (c === "\r" && body[i + 1] === "\n") i++;
      rows.push([...row, cell]);
      row = [];
      cell = "";
    } else cell += c;
  }
  if (cell || row.length) rows.push([...row, cell]);
  return rows.filter((r) => r.some((value) => value.trim()));
}

export const toCsv = (rows: (string | number)[][]) =>
  "﻿" +
  rows
    .map((row) =>
      row.map((value) => (/[";\n\r]/.test(String(value)) ? `"${String(value).replace(/"/g, '""')}"` : value)).join(";"),
    )
    .join("\r\n");

/**
 * A number as it is written, in German or English notation: "1.234,50 €", "1,234.50", "2,5", "12".
 * Only a currency sign may stand around it. Anything else ("600x400", "ca. 5", "1/2") is no number and stays undefined;
 * the caller keeps the text as typed.
 */
export function parseNumber(text: string): number | undefined {
  const value = text.trim().replace(/^(€|\$|£|EUR)\s*/, "").replace(/\s*(€|\$|£|EUR)$/, "");
  const plain = /^[+-]?\d+$/;
  const comma = /^[+-]?\d*,\d+$/;
  const dot = /^[+-]?\d*\.\d+$/;
  const dots = /^[+-]?\d{1,3}(\.\d{3})+$/;
  const german = /^[+-]?\d{1,3}(\.\d{3})+,\d+$/;
  const english = /^[+-]?\d{1,3}(,\d{3})+\.\d+$/;
  let clean: string;
  if (plain.test(value)) clean = value;
  else if (comma.test(value)) clean = value.replace(",", ".");
  else if (dots.test(value)) clean = value.replace(/\./g, "");
  else if (dot.test(value)) clean = value;
  else if (german.test(value)) clean = value.replace(/\./g, "").replace(",", ".");
  else if (english.test(value)) clean = value.replace(/,/g, "");
  else return undefined;
  const number = Number(clean);
  return Number.isFinite(number) ? number : undefined;
}

/** A number the way the locale writes it, with every decimal and without digit grouping. */
export const plainNumber = (value: number, locale: string) =>
  value.toLocaleString(locale, { maximumFractionDigits: 20, useGrouping: false });
