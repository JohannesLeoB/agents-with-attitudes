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

/** German and English notation: "1.234,50 €", "1,234.50", "12". Empty or unreadable stays undefined. */
export function parseNumber(text: string): number | undefined {
  let value = text.replace(/[^\d,.-]/g, "");
  if (!/\d/.test(value)) return undefined;
  if (value.lastIndexOf(",") > value.lastIndexOf(".")) value = value.replace(/\./g, "").replace(",", ".");
  else if (/^-?\d{1,3}(\.\d{3})+$/.test(value)) value = value.replace(/\./g, "");
  else value = value.replace(/,/g, "");
  const number = Number(value);
  return Number.isFinite(number) ? number : undefined;
}
