// The projects in a plain browser: the same calls as desktop/src/main/projects.ts, run on the sample world in acceptance/world, kept in IndexedDB.
// Only the bridge imports this. A sample project is a record like the app's (folder name parts and facts) plus `extras`: the tasks, milestones and
// times that in the app come from ClickUp and Clockodo, and the files the browser keeps itself.
import { get, set } from "idb-keyval";
import sample from "@world/sample_projects.json";
import * as folderName from "../../../shared/folder_name";
import { emptyFacts, mergeFacts, readFacts, type Facts } from "../../../shared/project_facts";
import type { FolderRules, ProjectDraft, ProjectFileEntry, ProjectRecord, ProjectRef, ProjectRename } from "../../../shared/project_record";
import type { Failure } from "../../../shared/result";
import type { SettingsResult } from "../bridge";
import { fileBlob, keepFile } from "../files";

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

let loaded: Promise<ProjectRecord[]> | undefined;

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

const kept = (rules?: FolderRules) =>
  (loaded ??= get<ProjectRecord[]>("projects-world").then((saved) => saved ?? seed(rules ?? { rootPattern: "", factsFile: "", leadFolder: "", folders: [] })));
const save = async (records: ProjectRecord[]) => void (await set("projects-world", records));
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
  loaded = Promise.resolve(next);
  await save(next);
  return { record: structuredClone(record) };
}
