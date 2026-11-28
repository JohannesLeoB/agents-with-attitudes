const SKIP = new Set(
  (
    "ii iii iv jr sr de la del y von van der den da di du prof dr dr.-ing dipl.-ing dipl ing mag med herr frau mr mrs ms " +
    "gmbh mbh ag kg co ohg gbr ug e.k e.v se ltd inc llc plc sa"
  ).split(" "),
);

export function initials(name: string) {
  const words = name
    .replace(/\([^)]*\)?|\[[^\]]*\]?|["'“”„«»]/g, " ")
    .split(/\s+/)
    .filter((word) => /[\p{L}\p{N}]/u.test(word) && !SKIP.has(word.toLowerCase().replace(/[.,]+$/, "")));
  if (!words.length) return "";
  const face = (word: string) => /[\p{L}\p{N}]/u.exec(word)![0].toUpperCase();
  return words.length > 1 ? face(words[0]) + face(words[words.length - 1]) : face(words[0]);
}

export const fileSize = (bytes: number) =>
  bytes >= 1_000_000
    ? `${(bytes / 1_000_000).toFixed(1).replace(".", ",")} MB`
    : `${Math.max(1, Math.round(bytes / 1000))} KB`;

const startOfDay = (date: Date) => new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
export const daysBetween = (from: Date, to: Date) => Math.round((startOfDay(to) - startOfDay(from)) / 86_400_000);

export function listDate(iso: string, now = new Date()) {
  const date = new Date(iso);
  const days = daysBetween(date, now);
  if (days === 0) return date.toLocaleTimeString("de-DE", { hour: "2-digit", minute: "2-digit" });
  if (days === 1) return "Gestern";
  if (days === -1) return "Morgen";
  if (days > 1 && days < 7) return date.toLocaleDateString("de-DE", { weekday: "long" });
  return date.toLocaleDateString("de-DE", { day: "2-digit", month: "2-digit", year: "2-digit" });
}

export const longDate = (iso: string) =>
  new Date(iso).toLocaleString("de-DE", { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });

export const shortDate = (iso: string) => new Date(iso).toLocaleDateString("de-DE", { day: "numeric", month: "short" });

export const count = (n: number, one: string, many: string) => `${n.toLocaleString("de-DE")} ${n === 1 ? one : many}`;

export const matches = (needle: string, ...haystack: (string | undefined)[]) => {
  const words = needle.toLowerCase().split(/\s+/).filter(Boolean);
  const text = haystack.join("\n").toLowerCase();
  return words.every((word) => text.includes(word));
};
