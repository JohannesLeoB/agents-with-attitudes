import { knowledgeRead } from "../../core/bridge";
import { matchesItem } from "../../core/format";
import { go } from "../../core/navigate";
import { createStore } from "../../core/store";
import { language, t } from "../../core/texts";
import type { Atom, Concept, KnowledgeSet, Problem, Source } from "../../../shared/knowledge_record";

/** The facets an atom can be filtered by, in the order the left lane lists them. */
export type Facet = "domain" | "kind" | "status" | "evidence" | "stage";
export const FACETS: Facet[] = ["domain", "kind", "status", "evidence", "stage"];

/** The values the schema names, in its order. Values found in the data that are not here are listed after them, with their own text as label. */
const KNOWN: Record<Facet, string[]> = {
  domain: ["carcass", "drawer", "front", "board", "edge", "hardware", "appliance", "layout", "drawing", "production", "data", "skill"],
  kind: ["rule", "dimension", "pattern", "style", "fact", "problem", "solution", "trick"],
  status: ["decided", "proposed", "open"],
  evidence: ["verified", "extracted", "derived", "uncertain", "master_data", "owner", "interpretation"],
  stage: ["design", "production"],
};

/** An atom with where it came from. `key` is unique over all sets. */
export type Item = { key: string; set: string; atom: Atom; haystack: string };
export type Facets = Partial<Record<Facet, string>>;

type Data = { sets: KnowledgeSet[]; items: Item[]; concepts: Map<string, Concept>; sources: Map<string, Source>; done: boolean };
const empty: Data = { sets: [], items: [], concepts: new Map(), sources: new Map(), done: false };

/** What came through the bridge. Not kept between runs: the packs folder is the truth. */
export const knowledge = createStore("knowledge-data", empty, false);
/** What is only on screen. */
export const view = createStore("knowledge-view", { facets: {} as Facets, needle: null as string | null, selected: "" }, false);

const keyOf = (set: string, id: string) => `${set}/${id}`;
const label = (concept: Concept) => (language === "en" ? concept.label_en || concept.label_de : concept.label_de || concept.label_en) || concept.id;

const plain = (value: unknown) => value === null || ["string", "number", "boolean"].includes(typeof value);
/** A stored field as text: the raw value of a field of the wrong type is shown as it is. */
export const str = (value: unknown) => (plain(value) && value !== null ? String(value) : "");
/** A stored list of texts; a single plain value counts as a list of one. */
export const list = (value: unknown): string[] =>
  Array.isArray(value) ? value.filter((entry) => plain(entry) && entry !== null).map(String) : str(value) ? [str(value)] : [];
/** A stored list of records; whatever is no record is left out. */
export const records = <T extends object>(value: unknown): T[] =>
  Array.isArray(value) ? (value.filter((entry) => typeof entry === "object" && entry !== null && !Array.isArray(entry)) as T[]) : [];

function build(sets: KnowledgeSet[]): Data {
  const concepts = new Map<string, Concept>();
  const sources = new Map<string, Source>();
  const items: Item[] = [];
  for (const set of sets) {
    for (const concept of set.concepts) concepts.set(keyOf(set.id, concept.id), concept);
    for (const source of set.sources) sources.set(keyOf(set.id, source.id), source);
    for (const atom of set.atoms) {
      const words = list(atom.concepts).flatMap((id) => {
        const concept = concepts.get(keyOf(set.id, id));
        return concept ? [concept.label_de, concept.label_en, ...(concept.synonyms_de ?? []), ...(concept.synonyms_en ?? [])] : [];
      });
      const value = atom.value && typeof atom.value === "object" ? atom.value : {};
      const cited = records<NonNullable<Atom["sources"]>[number]>(atom.sources).flatMap((entry) => {
        const source = sources.get(keyOf(set.id, str(entry.id)));
        return [entry.id, entry.locator, source?.title, source?.publisher, source?.edition, source?.location].map(str);
      });
      const linked = records<NonNullable<Atom["links"]>[number]>(atom.links).flatMap((link) => [link.rel, link.to].map(str));
      const haystack = [
        atom.id, atom.statement_de, atom.statement_en, atom.formula, atom.condition, atom.rule, atom.note, atom.proposed_by, atom.decided_by,
        ...list(atom.applies_to), ...words, valueText(atom.value), value.start, value.min, value.max, value.unit, ...cited, ...linked,
      ].map(str).filter(Boolean).join("\n");
      items.push({ key: keyOf(set.id, atom.id), set: set.id, atom, haystack });
    }
  }
  return { sets, items, concepts, sources, done: true };
}

/** Reads the knowledge sets. A set that cannot be read is no set; the area then shows its empty state. */
export async function loadKnowledge() {
  try {
    knowledge.set(build(await knowledgeRead()));
  } catch (error) {
    console.error("Wissen nicht lesbar", error);
    knowledge.set({ ...empty, done: true });
  }
}

const valueOf = (item: Item, facet: Facet) => String(item.atom[facet] ?? "");

/** The atoms that pass every facet but `except`, and the search text. */
export function passing(items: Item[], facets: Facets, needle: string | null, except?: Facet) {
  return items.filter(
    (item) => FACETS.every((facet) => facet === except || !facets[facet] || valueOf(item, facet) === facets[facet]) && (!needle?.trim() || matchesItem(needle, item, item.haystack)),
  );
}

export type FacetValue = { value: string; label: string; count: number };
/** The values of a facet with the number of atoms each would show with the other facets and the search applied. */
export function facetValues(items: Item[], facets: Facets, needle: string | null, facet: Facet): FacetValue[] {
  const rest = passing(items, facets, needle, facet);
  const seen = [...new Set(items.map((item) => valueOf(item, facet)).filter(Boolean))].filter((value) => !KNOWN[facet].includes(value)).sort();
  return [...KNOWN[facet], ...seen]
    .map((value) => ({ value, label: valueLabel(facet, value), count: rest.filter((item) => valueOf(item, facet) === value).length }))
    .filter((entry) => entry.count > 0 || facets[facet] === entry.value);
}

/** The text for a facet value, or the value itself when no text names it. */
export const valueLabel = (facet: Facet, value: unknown) => {
  const text = str(value);
  return text ? named(["knowledge", facet, text].join("."), text) : "";
};

/** The text of a key, or `fallback` when no text names it (a value the data has and the texts do not know). */
export function named(key: string, fallback: string) {
  const text = t(key);
  return text === key ? fallback : text;
}

export const shown = (item: Item) => str(language === "en" ? item.atom.statement_en || item.atom.statement_de : item.atom.statement_de || item.atom.statement_en);
export const other = (item: Item) => str(language === "en" ? item.atom.statement_de : item.atom.statement_en);

export const conceptLabel = (item: Item, id: string) => {
  const concept = knowledge.get().concepts.get(keyOf(item.set, id));
  return concept ? label(concept) : id;
};
export const sourceOf = (item: Item, id: string) => knowledge.get().sources.get(keyOf(item.set, id));
/** The atom a link points to, when it is one and it is in the same set. */
export const target = (item: Item, to: string) => knowledge.get().items.find((other) => other.key === keyOf(item.set, to));

export function problems(): { set: string; problem: Problem }[] {
  return knowledge.get().sets.flatMap((set) => set.problems.map((problem) => ({ set: set.id, problem })));
}

export const unitText = (unit: string | undefined) => (unit ? named("knowledge.unit." + unit, unit) : "");

/** The value as a person reads it: "19 mm", "8 bis 9 mm". */
export function valueText(value: Atom["value"]): string {
  if (!value || typeof value !== "object") return "";
  const unit = unitText(str(value.unit));
  const [start, min, max] = [value.start, value.min, value.max].map(str);
  if (min && max) return t("knowledge.value.range", min, max, unit).trim();
  if (min) return t("knowledge.value.atLeast", min, unit).trim();
  if (max) return t("knowledge.value.atMost", max, unit).trim();
  return start ? t("knowledge.value.single", start, unit).trim() : "";
}

/** Chooses an atom. One the facets or the search hide clears them, so the row is there to be seen. */
export function select(key: string) {
  const { facets, needle } = view.get();
  const hidden = !passing(knowledge.get().items, facets, needle).some((item) => item.key === key);
  view.set(hidden ? { selected: key, facets: {}, needle: null } : { selected: key });
}

export const toggleFacet = (facet: Facet, value: string) =>
  view.set((state) => ({ facets: { ...state.facets, [facet]: state.facets[facet] === value ? undefined : value } }));
export const clearFacets = () => view.set({ facets: {}, needle: null });

/** The chosen atom when the list shows it; otherwise the first one in the list, or none when the list is empty. */
export const chosen = (list: Item[], selected: string) => list.find((item) => item.key === selected) ?? list[0];

export function open(key: string) {
  go("knowledge");
  select(key);
}
