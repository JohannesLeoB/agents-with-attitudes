const particles = new Set("ii iii iv jr jr. sr sr. de la del y von van der den da di du".split(" "));
const titles = new Set(
  (
    "prof prof. dr dr. dr.-ing. dr.-ing dipl.-ing. dipl.-ing dipl. ing. mag. mag med. rer. nat. herr frau " +
    "mr mr. mrs mrs. ms ms. mme mme."
  ).split(" "),
);
const companyForms = new Set(
  "gmbh mbh ag kg co co. ohg gbr ug e.k. e.v. se ltd ltd. inc inc. llc plc sa s.a.".split(" "),
);
const face = (word: string) => (word.match(/\p{L}/u)?.[0] ?? "").toUpperCase();

/**
 * Port of Initials.from in Swift: first and last word's letter, skipping titles, particles, company forms
 * and numbers with units. "Müller, Anna" reads as "Anna Müller".
 */
export function initials(name: string): string {
  let text = name.replace(/\([^)]*\)?|\[[^\]]*\]?/g, " ").replace(/["'“”„«»]/g, "");
  const parts = text
    .split(/,(.*)/s)
    .filter((part) => part !== undefined)
    .slice(0, 2)
    .map((part) => part.trim());
  if (parts.length === 2 && parts[1] && parts[0].split(" ").length <= 2 && !companyForms.has(parts[1].toLowerCase()))
    text = parts[1] + " " + parts[0];
  text = text.trim().replace(/^An\s+(?=\S+\s+\S)/, "");
  const all = text.split(/\s+/).filter(Boolean);
  const words = all.filter((word, index) => {
    if (/^\d/.test(word)) return false;
    if (index > 0 && word.length <= 3 && /^\d/.test(all[index - 1])) return false;
    const lower = word.toLowerCase();
    return (
      /\p{L}/u.test(word) &&
      !particles.has(lower) &&
      !titles.has(lower) &&
      !companyForms.has(lower) &&
      !companyForms.has(lower.replace(/^[,.]+|[,.]+$/g, ""))
    );
  });
  if (!words.length) return "";
  const lead = face(words[0]);
  if (words.length === 1 || lead.toLowerCase() === lead.toUpperCase()) return lead;
  return lead + face(words[words.length - 1]);
}

/** What the avatar shows: the user's own short code, or the initials of their name. */
export const avatar = (code: string, name: string) => (code.trim() ? code.trim().slice(0, 3) : initials(name));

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
