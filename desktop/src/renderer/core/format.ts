import words from "@resources/name_words.json";
import { locale, statusLabel, t } from "./texts";

const particles = new Set(words.particles);
const titles = new Set(words.titles);
const companyForms = new Set(words.companyForms);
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
    ? `${new Intl.NumberFormat(locale, { minimumFractionDigits: 1, maximumFractionDigits: 1 }).format(bytes / 1_000_000)} MB`
    : `${Math.max(1, Math.round(bytes / 1000))} KB`;

const startOfDay = (date: Date) => new Date(date.getFullYear(), date.getMonth(), date.getDate()).getTime();
export const daysBetween = (from: Date, to: Date) => Math.round((startOfDay(to) - startOfDay(from)) / 86_400_000);

export function listDate(iso: string, now = new Date()) {
  const date = new Date(iso);
  const days = daysBetween(date, now);
  if (days === 0) return date.toLocaleTimeString(locale, { hour: "2-digit", minute: "2-digit" });
  if (days === 1) return t("shell.date.yesterday");
  if (days === -1) return t("shell.date.tomorrow");
  if (days > 1 && days < 7) return date.toLocaleDateString(locale, { weekday: "long" });
  return date.toLocaleDateString(locale, { day: "2-digit", month: "2-digit", year: "2-digit" });
}

export const longDate = (iso: string) =>
  new Date(iso).toLocaleString(locale, { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });

export const shortDate = (iso: string) => new Date(iso).toLocaleDateString(locale, { day: "numeric", month: "short" });

/**
 * Fills "{name}" places of a template from `values`. A line is kept only when it names nothing or at least one of its places has a value;
 * blank lines are dropped and each line is trimmed. A template that names places and finds none gives "".
 */
export function fillTemplate(template: string, values: Record<string, string | undefined>) {
  let named = 0;
  let filled = 0;
  const text = template.replace(/\{([^{}]*)\}/g, (_, key: string) => {
    const value = values[key] ?? "";
    named++;
    if (value.trim()) filled++;
    return value;
  });
  if (named && !filled) return "";
  return text
    .split("\n")
    .map((line) => line.trim())
    .filter(Boolean)
    .join("\n");
}

/** Case and diacritics set aside: "muller" meets "Müller". */
export const plain = (text: string) => text.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();

/** Case, diacritics and decimal notation set aside: "muller" meets "Müller", "18,5" meets "18.5". */
export const fold = (text: string) =>
  plain(text)
    .replace(/ß/g, "ss")
    .replace(/(\d),(?=\d)/g, "$1.");

const folded = new WeakMap<object, string>();

/**
 * Whether the needle's words all occur in the item's text. With `item` (an object that stays the same while its text does)
 * the text is folded once and kept with it, so typing folds only the needle.
 */
export const matches = (needle: string, ...haystack: (string | undefined)[]) => {
  const words = fold(needle).split(/\s+/).filter(Boolean);
  const text = fold(haystack.join("\n"));
  return words.every((word) => text.includes(word));
};

export const matchesItem = (needle: string, item: object, ...haystack: (string | undefined)[]) => {
  let text = folded.get(item);
  if (text === undefined) folded.set(item, (text = fold(haystack.join("\n"))));
  const kept = text;
  return fold(needle).split(/\s+/).filter(Boolean).every((word) => kept.includes(word));
};

/** A token's number from Resources/tokens.css at run time, for measures code needs (lane widths, thresholds). */
export const token = (name: string, element: Element = document.documentElement) =>
  parseFloat(getComputedStyle(element).getPropertyValue(name)) || 0;

/** A status as a list entry shows it: its label and the letters of its mark. */
export const statusFace = (vocabulary: string, status: string) => {
  const label = statusLabel(vocabulary, status);
  return { label, letters: initials(label) || "–" };
};
