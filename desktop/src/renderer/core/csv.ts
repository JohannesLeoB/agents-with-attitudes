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

/** A number the way the locale writes it, with every decimal and without digit grouping. */
export const plainNumber = (value: number, locale: string) =>
  value.toLocaleString(locale, { maximumFractionDigits: 20, useGrouping: false });
