// The projects in a plain browser: the same calls as desktop/src/main/projects.ts, run on the sample world in acceptance/world, kept in IndexedDB.
// Only the bridge imports this. A sample project is a record like the app's (folder name parts and facts) plus `extras`: the tasks, milestones and
// times that in the app come from ClickUp and Clockodo, and the files the browser keeps itself.
import pack from '@resources/estimate_pack.json'
import sample from '@world/sample_projects.json'
import type { Failure } from '../../../shared/basics'
import { answer } from '../../../shared/estimate/calls'
import { Estimator } from '../../../shared/estimate/engine'
import { readPack } from '../../../shared/estimate/pack'
import * as folderName from '../../../shared/folder_name'
import { emptyFacts, type Facts, mergeFacts, readFacts } from '../../../shared/project_facts'
import type { FolderRules, ProjectDraft, ProjectFileEntry, ProjectRecord, ProjectRef, ProjectRename } from '../../../shared/project_record'
import type { SettingsResult } from '../bridge'
import { fileBlob, keepFile } from '../files'
import { keptWorld } from '../store'
import { Ledger, memoryTables } from '../../../shared/estimate/learning'

// ======== projects ========

type Raw = {
  id: string;
  number: string;
  customer: string;
  title: string;
  kind: string;
  phase: string;
  values: Record<string, string>;
  tasks: unknown[];
  milestones: unknown[];
  times: unknown[];
  archived?: boolean;
  supplementTo?: string;
};

/** The sample projects as the app would read their folders: the number gives year and serial, the folder name follows the scheme. */
function seed(rules: FolderRules): ProjectRecord[] {
  const pattern = rules.rootPattern;
  return (sample.projects as unknown as Raw[]).map((raw) => {
    const [year, serial] = raw.number.split("-").map(Number);
    return {
      id: folderName.id(year, serial),
      name: folderName.name(pattern, year, serial, raw.customer, ""),
      lead: false,
      year,
      serial,
      customer: raw.customer,
      code: "",
      facts: {
        ...emptyFacts(),
        title: raw.title,
        customer: raw.customer,
        kind: raw.kind,
        phase: raw.phase,
        archived: !!raw.archived,
        supplementTo: raw.supplementTo ?? "",
        fields: raw.values,
      },
      factsStatus: "loaded",
      extras: { tasks: raw.tasks, milestones: raw.milestones, times: raw.times, material: [], files: [] },
    };
  });
}

const world = keptWorld("projects-world", seed);
const kept = (rules?: FolderRules) => world.load(rules ?? { rootPattern: "", factsFile: "", leadFolder: "", folders: [] });
const save = world.save;
const find = (records: ProjectRecord[], ref: ProjectRef) => records.find((record) => record.name === ref.name && record.lead === ref.lead);
const unknown = (): Failure => ({ error: { key: "projects.app.unknown", args: [] } });

export async function list(rules: FolderRules) {
  return { projects: structuredClone(folderName.newestFirst(await kept(rules))) };
}

/** As main/projects.ts rename: the name, or the year and serial of the number put into the name; the id follows the number. */
export async function rename(rules: FolderRules, ref: ProjectRef, change: ProjectRename): Promise<{ record: ProjectRecord } | Failure> {
  const records = await kept(rules);
  const record = find(records, ref);
  if (!record) return unknown();
  let name = record.name;
  if (change.name !== undefined) name = change.name.trim();
  else if (change.number !== undefined) {
    const typed = /^\s*(\d{4})\D+(\d+)\s*$/.exec(change.number);
    if (!typed) return { error: { key: "projects.error.number", args: [change.number] } };
    name = folderName.renumber(record.name, rules.rootPattern, Number(typed[1]), Number(typed[2])) ?? record.name;
    record.year = Number(typed[1]);
    record.serial = Number(typed[2]);
    record.id = folderName.id(record.year, record.serial);
  }
  if (!name || /[/\0]/.test(name) || name === "." || name === "..") return { error: { key: "projects.error.folderName", args: [name] } };
  if (name !== record.name && find(records, { name, lead: record.lead })) return { error: { key: "projects.app.exists", args: [] } };
  record.name = name;
  await save(records);
  return { record: structuredClone(record) };
}

export async function files(ref: ProjectRef): Promise<{ files: ProjectFileEntry[] } | Failure> {
  const record = find(await kept(), ref);
  return record ? { files: structuredClone((record.extras?.files as ProjectFileEntry[]) ?? []) } : unknown();
}

export async function write(ref: ProjectRef, old: Facts, next: Facts): Promise<SettingsResult & { aside?: string }> {
  const records = await kept();
  const record = find(records, ref);
  if (!record) return unknown();
  record.facts = readFacts(mergeFacts(record.facts as unknown as Record<string, unknown>, readFacts(old), readFacts(next)).merged);
  await save(records);
  return {};
}

export async function keep(ref: ProjectRef, extras: Record<string, unknown>): Promise<SettingsResult> {
  const records = await kept();
  const record = find(records, ref);
  if (!record) return unknown();
  record.extras = { ...record.extras, ...structuredClone(extras) };
  await save(records);
  return {};
}

export async function addFiles(ref: ProjectRef, folder: string, added: File[]): Promise<{ files: ProjectFileEntry[] } | Failure> {
  const records = await kept();
  const record = find(records, ref);
  if (!record) return unknown();
  const stored = await Promise.all(added.map(keepFile));
  record.extras = { ...record.extras, files: [...((record.extras?.files as ProjectFileEntry[]) ?? []), ...stored.map((file) => ({ ...file, folder }))] };
  await save(records);
  return { files: structuredClone(record.extras.files as ProjectFileEntry[]) };
}

export const blob = (file: ProjectFileEntry) => fileBlob(file.id);

/** As main/projects.ts create: the next serial of the year, the folder named by the scheme, the facts as handed. */
export async function create(rules: FolderRules, draft: ProjectDraft): Promise<{ record: ProjectRecord } | Failure> {
  const records = await kept(rules);
  const lead = draft.start === "lead";
  const facts = readFacts(draft.facts);
  const pattern = rules.rootPattern;
  const leads = rules.leadFolder.trim();
  if (lead ? !leads : !folderName.numbered(pattern)) return { error: { key: lead ? "projects.app.noLeadFolder" : "projects.app.noPattern", args: [] } };
  const serial = folderName.nextSerial(draft.year, records);
  const name = lead
    ? [facts.customer, facts.title].map(folderName.safeName).filter(Boolean).join(" ")
    : folderName.name(pattern, draft.year, serial, facts.customer, facts.code);
  if (find(records, { name, lead })) return { error: { key: "projects.app.exists", args: [] } };
  const record: ProjectRecord = {
    id: lead ? `${leads}/${name}` : folderName.id(draft.year, serial),
    name,
    lead,
    year: lead ? undefined : draft.year,
    serial: lead ? undefined : serial,
    customer: facts.customer,
    code: facts.code,
    facts,
    factsStatus: "loaded",
    extras: { tasks: [], milestones: [], times: [], material: [], files: [] },
  };
  const next = [record, ...records];
  world.reset(next);
  await save(next);
  return { record: structuredClone(record) };
}

const filesOf = (record: ProjectRecord) => (record.extras?.files as ProjectFileEntry[] | undefined) ?? [];
const keepFiles = (record: ProjectRecord, next: ProjectFileEntry[], aside?: Record<string, ProjectFileEntry>) =>
  void (record.extras = { ...record.extras, files: next, ...(aside ? { aside } : {}) });
const asideOf = (record: ProjectRecord) => (record.extras?.aside as Record<string, ProjectFileEntry> | undefined) ?? {};

/** As main/projects.ts removeFile: the file leaves the list and waits under a stamp. */
export async function removeFile(ref: ProjectRef, id: string): Promise<{ aside: string } | Failure> {
  const records = await kept();
  const record = find(records, ref);
  const file = record && filesOf(record).find((entry) => entry.id === id && !entry.directory);
  if (!record || !file) return unknown();
  const stamp = new Date().toISOString().replace(/[:.]/g, "-") + "_" + id;
  keepFiles(record, filesOf(record).filter((entry) => entry.id !== id), { ...asideOf(record), [stamp]: file });
  await save(records);
  return { aside: stamp };
}

export async function restoreFile(ref: ProjectRef, aside: string, id: string): Promise<SettingsResult> {
  const records = await kept();
  const record = find(records, ref);
  const file = record && asideOf(record)[aside];
  if (!record || !file || file.id !== id) return unknown();
  const { [aside]: _gone, ...rest } = asideOf(record);
  keepFiles(record, [...filesOf(record), file], rest);
  await save(records);
  return {};
}

export async function addFolder(ref: ProjectRef, relative: string): Promise<{ made: string } | Failure> {
  const records = await kept();
  const record = find(records, ref);
  if (!record) return unknown();
  const parts = relative.split("/").filter(Boolean);
  if (!parts.length || parts.some((part) => part === "." || part === "..")) return { error: { key: "projects.error.folderName", args: [relative] } };
  const entries = filesOf(record);
  const made: ProjectFileEntry[] = [];
  parts.forEach((name, at) => {
    const id = parts.slice(0, at + 1).join("/");
    if (!entries.some((entry) => entry.id === id)) made.push({ id, name, size: 0, type: "", folder: parts.slice(0, at).join("/"), directory: true });
  });
  keepFiles(record, [...entries, ...made]);
  await save(records);
  return { made: made[0]?.id ?? "" };
}

export async function removeFolder(ref: ProjectRef, relative: string): Promise<SettingsResult> {
  const records = await kept();
  const record = find(records, ref);
  if (!record) return unknown();
  keepFiles(record, filesOf(record).filter((entry) => entry.id !== relative));
  await save(records);
  return {};
}

/** As main/projects.ts promote: the lead gets the next serial of the year and the name the scheme gives; it is no lead any more. */
export async function promote(rules: FolderRules, ref: ProjectRef, year: number): Promise<{ record: ProjectRecord } | Failure> {
  const records = await kept(rules);
  const record = find(records, ref);
  if (!record) return unknown();
  if (!folderName.numbered(rules.rootPattern)) return { error: { key: "projects.app.noPattern", args: [] } };
  const serial = folderName.nextSerial(year, records);
  record.name = folderName.name(rules.rootPattern, year, serial, record.customer, record.code);
  record.id = folderName.id(year, serial);
  record.year = year;
  record.serial = serial;
  record.lead = false;
  record.facts = { ...record.facts, lead: false };
  await save(records);
  return { record: structuredClone(record) };
}

export async function demote(rules: FolderRules, ref: ProjectRef, leadName: string): Promise<{ record: ProjectRecord } | Failure> {
  const records = await kept(rules);
  const record = find(records, ref);
  if (!record) return unknown();
  record.name = leadName;
  record.id = `${rules.leadFolder.trim()}/${leadName}`;
  record.year = undefined;
  record.serial = undefined;
  record.lead = true;
  record.facts = { ...record.facts, lead: true };
  await save(records);
  return { record: structuredClone(record) };
}

// ======== The estimator ========

// The estimator in a browser: the same engine and ledger code as the main process, with the ledger kept in memory while the page lives. A browser has no company tables, so it
// estimates with the pack's numbers and says so on the card.

const ledger = new Ledger(memoryTables());
const estimator = new Estimator({
  pack: readPack(pack),
  ledger,
  company: async () => ({ state: "notSet" }),
  corpus: async () => ({ state: "notSet" }),
  referenceYear: () => new Date().getFullYear(),
});

export const estimate = (op: string, args?: unknown) =>
  answer(estimator, ledger, { offers: async () => ({ state: "notSet" }), refresh: () => estimator.refresh(), failure: (note) => note.key }, op, args);
