// The projects area's state. The projects are the Swift app's folders (in a plain browser, the sample world); both come through the bridge:
// loaded at start, every change written back into the project's facts file. Only what is on screen (scope, view, open cards) is kept by this app itself.
import type { Piece } from "../../core/checkout";
import type { Result } from "../../../shared/basics";
import {
  connectable,
  projectFileBlob,
  projectsAddFiles,
  projectsAddFolder,
  projectsDemote,
  projectsPromote,
  projectsRemoveFile,
  projectsRemoveFolder,
  projectsRestoreFile,
  projectsCreate,
  projectsFiles,
  projectsKeep,
  projectsList,
  projectsRename,
  projectsWrite,
  readServices,
  type Facts,
  type FolderRules,
  type ProjectFileEntry,
  type ProjectRecord,
  type ProjectRef,
} from "../../core/bridge";
import { exportFile } from "../../core/files";
import { fail, notify, reason, record } from "../../core/notices";
import { createStore, joinStores, newId, onTop, patch, without } from "../../core/store";
import * as folderName from "../../../shared/folder_name";
import { emptyFacts, fieldText } from "../../../shared/project_facts";
import { onConnectionsChange } from "../../core/connectors";
import { settings } from "../settings/model";
import * as service from "./services";
import type { CalendarEvent } from "../../../shared/connector_record";
import { connect } from "../../core/bridge";
import { fieldName } from "../settings/form";
import { statusLabel, t } from "../../core/texts";
import { registerProjects } from "../../core/estimate";

export type Status = "open" | "doing" | "done";
export type Task = { id: string; title: string; status: Status; due?: string };
export type Milestone = { id: string; title: string; date: string; done: boolean };
export type Time = { id: string; date: string; hours: number; text: string };
export type ProjectFile = ProjectFileEntry;
/** Which part of a project's material a line belongs to; a line without one was added before the parts existed. */
export type MaterialPart = "sampling" | "estimate" | "order";
export const MATERIAL_PARTS: MaterialPart[] = ["sampling", "estimate", "order"];
/** A line of a project's material is an entry of the facts file's `cart`: where the entry lies in the Stash (`place`, `position`) and how many. `part` is this app's own key. */
export type MaterialLine = { id: string; place: string; position: number; amount: number; part?: MaterialPart };

const isObject = (value: unknown): value is Record<string, unknown> => !!value && typeof value === "object" && !Array.isArray(value);
/** CartItem: a text place, a whole position and a quantity (decimals included); any other entry is kept in the file as it is and not shown. */
const readableCart = (entry: unknown): entry is { place: string; position: number; quantity: number; part?: unknown } =>
  isObject(entry) && typeof entry.place === "string" && Number.isInteger(entry.position) && typeof entry.quantity === "number" && Number.isFinite(entry.quantity);
const lineId = (place: string, position: number, part?: string) => `${place}#${position}#${part ?? ""}`;
const partOf = (value: unknown): MaterialPart | undefined => MATERIAL_PARTS.find((part) => part === value);

/** The cart entries the area can read, as material lines. */
const materialOf = (cart: unknown[]): MaterialLine[] =>
  cart.filter(readableCart).map((entry) => {
    const part = partOf(entry.part);
    return { id: lineId(entry.place, entry.position, part), place: entry.place, position: entry.position, amount: entry.quantity, part };
  });

/** The cart after the lines changed: entries that were not read stay where they are, entries that stay keep every key they hold, new lines are added. */
function cartAfter(before: unknown[], lines: MaterialLine[]): unknown[] {
  const wanted = new Map(lines.map((line) => [line.id, line]));
  const used = new Set<string>();
  const kept = before.flatMap((entry) => {
    if (!readableCart(entry)) return [entry];
    const id = lineId(entry.place, entry.position, partOf(entry.part));
    const line = wanted.get(id);
    if (!line) return [];
    used.add(id);
    return [{ ...entry, quantity: line.amount }];
  });
  const added = lines.filter((line) => !used.has(line.id)).map((line) => ({ place: line.place, position: line.position, quantity: line.amount, ...(line.part ? { part: line.part } : {}) }));
  return [...kept, ...added];
}

export type Project = {
  id: string;
  /** Year and serial from the folder name; empty for a lead or a folder that is not numbered. */
  number: string;
  customer: string;
  title: string;
  kind: string;
  phase: string;
  /** The folder's name. */
  name: string;
  values: Record<string, string>;
  tasks: Task[];
  milestones: Milestone[];
  times: Time[];
  files: ProjectFile[];
  material: MaterialLine[];
  archived?: boolean;
  supplementTo?: string;
  lead?: boolean;
  note: string;
  favorite: boolean;
  /** The links as stored: those the area can read and those it cannot, which stay as they are. */
  links: unknown[];
  /** The facts file exists but cannot be read; the next change sets it aside. */
  unreadable?: boolean;
  /** The name the unreadable facts file was moved to, after a change set it aside. */
  aside?: string;
  /** The facts as read from the facts file: what a write is measured against, and what the area does not show (note, links, cart). */
  facts: Facts;
};

export type View = "list" | "tiles" | "board";
export type Scope = "all" | "incomplete" | "tasks" | "dates" | "archive" | `phase:${string}`;

export const STATUS = (["open", "doing", "done"] as Status[]).map((status): [Status, string] => [status, statusLabel("projects", status)]);

const list = (value: unknown): never[] => (Array.isArray(value) ? (value as never[]) : []);

/** One project folder as the area shows it. Tasks, milestones and times stay empty in the app: they come from ClickUp and Clockodo over the network. */
function toProject(record: ProjectRecord): Project {
  const extras = record.extras ?? {};
  return {
    id: record.id,
    number: record.year !== undefined && record.serial !== undefined ? folderName.id(record.year, record.serial) : "",
    customer: record.customer,
    title: record.facts.title,
    kind: record.facts.kind,
    phase: record.facts.phase,
    name: record.name,
    values: Object.fromEntries(Object.entries(record.facts.fields).map(([key, value]) => [key, fieldText(value)])),
    tasks: list(extras.tasks),
    milestones: list(extras.milestones),
    times: list(extras.times),
    files: list(extras.files),
    material: materialOf(record.facts.cart),
    archived: record.facts.archived,
    supplementTo: record.facts.supplementTo || undefined,
    lead: record.lead,
    note: record.facts.note,
    favorite: record.facts.favorite,
    links: record.facts.links,
    unreadable: record.factsStatus === "unreadable",
    facts: record.facts,
  };
}

const shown = createStore("projects.view", { scope: "all" as Scope, view: "list" as View, cards: [] as string[] });
const kept = createStore("projects.data", { list: [] as Project[] }, false);

/** The next appointments of the connected Google calendar; the dates of a project take those that name its number or customer. */
const calendar = createStore("projects.calendar", { events: [] as CalendarEvent[] }, false);

async function loadCalendar() {
  if (!connectable() || !services.get().list.includes("google")) return calendar.set({ events: [] });
  const found = await connect<CalendarEvent[]>("google", "events", "primary", undefined, 90);
  if ("error" in found) fail(t(found.error.key, ...found.error.args));
  else {
    calendar.set({ events: found.value });
    kept.set((s) => ({ list: [...s.list] }));
  }
}

/** The providers of the connected services; what a section shows when its service is not among them. */
export const services = createStore("projects.services", { list: [] as string[] }, false);

export type ProjectsState = ReturnType<typeof shown.get> & ReturnType<typeof kept.get>;

/** The same calls as any store (get, use, set). */
export const projects = joinStores(shown, kept, { dataKeys: ["list"] });

export const find = (id: string) => projects.get().list.find((p) => p.id === id);

const rules = (): FolderRules => {
  const { rootPattern, factsFile, leadFolder, folders } = settings.get().folder;
  return { rootPattern, factsFile, leadFolder, folders: folders as FolderRules["folders"] };
};
const refOf = (p: Pick<Project, "name" | "lead">): ProjectRef => ({ name: p.name, lead: !!p.lead });
const refused = (result: Result) => {
  if (!result.error) return false;
  fail(t(result.error.key, ...result.error.args));
  return true;
};
const setProject = (id: string, next: Partial<Project>) => kept.set((s) => ({ list: patch(s.list, id, next) }));

/** The files of a project folder, listed when its card opens. */
async function loadFiles(id: string) {
  const project = find(id);
  if (!project) return;
  const result = await projectsFiles(rules(), refOf(project));
  if ("error" in result && result.error) return void refused(result);
  if ("files" in result) setProject(id, { files: result.files });
}

/** Reads the projects through the bridge, after the settings (the folder scheme is among them). */
export async function loadProjects() {
  void readServices().then((list) => services.set({ list }), () => {});
  try {
    const { projects: records, problem } = await projectsList(rules());
    kept.set({ list: records.map(toProject) });
    if (problem) fail(t(problem.key, ...problem.args));
    await Promise.all(shown.get().cards.map(loadFiles));
    await Promise.all(shown.get().cards.map(loadServices));
    void loadCalendar();
  } catch (error) {
    fail(t("projects.app.readFailed", reason(error)));
  }
}

export const label = (p: Project) => [p.customer, p.title].filter(Boolean).join(" · ") || p.name;

/** Which of the company's required fields are still empty. */
export function missing(p: Project): string[] {
  const value: Record<string, string> = {
    ...p.values,
    phase: p.phase,
    kind: p.kind,
    customer: p.customer,
    title: p.title,
  };
  return settings.get().form.complete.filter((id) => !value[id]?.trim());
}

export function inScope(p: Project, scope: Scope) {
  if (scope === "archive") return !!p.archived;
  if (p.archived) return false;
  if (scope === "incomplete") return missing(p).length > 0;
  if (scope.startsWith("phase:")) return p.phase === scope.slice(6);
  return true;
}

/** Reads what the project's links bring: the tasks and milestones of its ClickUp list, the times of its Clockodo project. Only the app talks to the services. */
export async function loadServices(id: string) {
  const project = find(id);
  if (!project || !connectable()) return;
  const tasks = service.linkOf(project.links, service.TASKS);
  const time = service.linkOf(project.links, service.TIME);
  if (tasks && services.get().list.includes("clickup")) {
    const found = await service.fetchTasks(tasks);
    if ("error" in found) fail(t(found.error.key, ...found.error.args));
    else setProject(id, found.value);
  }
  if (time && services.get().list.includes("clockodo")) {
    const found = await service.fetchTimes(time);
    if ("error" in found) fail(t(found.error.key, ...found.error.args));
    else setProject(id, { times: found.value });
  }
}

export const openProject = (id: string) => {
  shown.set((s) => ({ cards: onTop(s.cards, id) }));
  void loadFiles(id);
  void loadServices(id);
};

/** The connections changed: which services answer is read again, and the open cards with them. */
onConnectionsChange(() => {
  void readServices().then((list) => {
    services.set({ list });
    void loadCalendar();
    shown.get().cards.forEach((id) => void loadServices(id));
  });
});
export const closeProject = (id: string) => shown.set((s) => ({ cards: without(s.cards, id) }));

/** The fields the facts file holds (values are its `fields`), and what only the sample world keeps or the services deliver. */
const FACT_KEYS = ["title", "customer", "kind", "phase", "archived", "supplementTo", "values", "note", "favorite", "links", "material"] as const;
const EXTRA_KEYS = ["tasks", "milestones", "times"] as const;

function factsAfter(before: Facts, next: Partial<Project>): Facts {
  const facts: Facts = { ...before };
  if (next.title !== undefined) facts.title = next.title;
  if (next.customer !== undefined) facts.customer = next.customer;
  if (next.kind !== undefined) facts.kind = next.kind;
  if (next.phase !== undefined) facts.phase = next.phase;
  if (next.archived !== undefined) facts.archived = next.archived;
  if (next.supplementTo !== undefined) facts.supplementTo = next.supplementTo;
  if (next.note !== undefined) facts.note = next.note;
  if (next.favorite !== undefined) facts.favorite = next.favorite;
  if (next.links !== undefined) facts.links = next.links;
  if (next.material !== undefined) facts.cart = cartAfter(before.cart, next.material);
  if (next.values !== undefined) {
    // A value that was not text and was not typed over stays what it was.
    const stored = before.fields;
    facts.fields = Object.fromEntries(
      Object.entries(next.values).map(([key, value]) => [key, key in stored && fieldText(stored[key]) === value ? stored[key] : value]),
    );
  }
  return facts;
}

/** What a committed edit of the card puts in the undo line: only the keys that differ, and of the form values only the fields that differ. */
function stepOf(before: Project, next: Partial<Project>): { old: Partial<Project>; now: Partial<Project> } | undefined {
  const old: Record<string, unknown> = {};
  const now: Record<string, unknown> = {};
  for (const key of Object.keys(next) as (keyof Project)[]) {
    if (key === "values") continue;
    if (JSON.stringify(before[key]) !== JSON.stringify(next[key])) {
      old[key] = before[key];
      now[key] = next[key];
    }
  }
  if (next.values) {
    const names = new Set([...Object.keys(before.values), ...Object.keys(next.values)]);
    const differ = [...names].filter((name) => before.values[name] !== next.values![name]);
    if (differ.length) {
      old.values = Object.fromEntries(differ.map((name) => [name, before.values[name]]));
      now.values = Object.fromEntries(differ.map((name) => [name, next.values![name]]));
    }
  }
  return Object.keys(now).length ? { old: old as Partial<Project>, now: now as Partial<Project> } : undefined;
}

/** Applies a step's keys onto the project as it is now: of the form values only the fields the step names, the others stay. */
const applied = (id: string, part: Partial<Project>): Partial<Project> => {
  if (!part.values) return part;
  const values = { ...(find(id)?.values ?? {}) };
  for (const [name, value] of Object.entries(part.values as Record<string, string | undefined>)) {
    if (value === undefined) delete values[name];
    else values[name] = value;
  }
  return { ...part, values };
};

/** A committed edit of the card: written, and filed as one step of the area's undo line, without a notice. Resolves to whether it was kept. */
export async function change(id: string, next: Partial<Project>): Promise<boolean> {
  const before = find(id);
  const step = before && !("number" in next || "name" in next) ? stepOf(before, next) : undefined;
  const kept = await write(id, next);
  if (kept && step)
    record({ undo: () => write(id, applied(id, step.old)), redo: () => write(id, applied(id, step.now)) });
  return kept;
}

/** Tasks, milestones and times: in the app they belong to ClickUp and Clockodo, in a browser the sample world keeps them. A change to the services is read back. */
async function keepExtras(before: Project, extras: Record<string, unknown>): Promise<Result> {
  if (!connectable()) return projectsKeep(refOf(before), extras);
  const failure = await service.sync(before.links, before, extras as Partial<Pick<Project, "tasks" | "milestones" | "times">>);
  void loadServices(before.id);
  return failure ?? {};
}

/** Shows the change at once and writes it; a refused write puts the old values back. Resolves to whether it was kept. */
async function write(id: string, next: Partial<Project>): Promise<boolean> {
  const before = find(id);
  if (!before) return false;
  if ("number" in next || "name" in next) return renameFolder(before, next);
  const facts = FACT_KEYS.some((key) => key in next) ? factsAfter(before.facts, next) : undefined;
  const extras = Object.fromEntries(EXTRA_KEYS.filter((key) => key in next).map((key) => [key, next[key]]));
  setProject(id, { ...next, ...(facts ? { facts } : {}) });
  try {
    const results = await Promise.all([
      facts ? projectsWrite(rules(), refOf(before), before.facts, facts) : {},
      Object.keys(extras).length ? keepExtras(before, extras) : {},
    ]);
    if (!results.map(refused).some(Boolean)) {
      const aside = (results[0] as { aside?: string }).aside;
      if (aside) {
        // The card says it once, in its own note; no notice repeats it.
        setProject(id, { unreadable: false, aside });
      }
      return true;
    }
  } catch (error) {
    fail(t("projects.app.writeFailed", reason(error)));
  }
  const old = Object.fromEntries(Object.keys(next).map((key) => [key, before[key as keyof Project]]));
  setProject(id, { ...old, facts: before.facts });
  return false;
}

/** Renames the folder on disk, by name or by number. The list is read again: the number moves a project in it, and the id can follow the folder. */
async function rename(ref: ProjectRef, change: { name?: string; number?: string }): Promise<ProjectRecord | undefined> {
  const old = projects.get().list.find((p) => p.name === ref.name && !!p.lead === ref.lead);
  try {
    const result = await projectsRename(rules(), ref, change);
    if ("error" in result) return void refused(result);
    if (old) shown.set((s) => ({ cards: s.cards.map((card) => (card === old.id ? result.record.id : card)) }));
    await loadProjects();
    return result.record;
  } catch (error) {
    fail(t("projects.app.writeFailed", reason(error)));
  }
}

async function renameFolder(before: Project, next: Partial<Project>): Promise<boolean> {
  const change = "name" in next ? { name: next.name } : { number: next.number };
  const record = await rename(refOf(before), change);
  if (!record) return false;
  const back = { name: before.name };
  const forth = { name: record.name };
  const there = { name: record.name, lead: record.lead };
  notify(t("projects.renamed", record.name), () => void rename(there, back), { redo: () => void rename(refOf(before), forth) });
  return true;
}

/** A change that says what happened and can be taken back. */
export async function changeWithUndo(id: string, next: Partial<Project>, said: string) {
  const before = find(id);
  if (!before) return;
  const old = Object.fromEntries(Object.keys(next).map((key) => [key, before[key as keyof Project]]));
  if (await write(id, next)) notify(said, () => write(id, old), { redo: () => write(id, next) });
}

export function setPhase(id: string, phase: string) {
  const project = find(id);
  if (!project || project.phase === phase) return;
  void changeWithUndo(id, { phase }, phase ? t("projects.phased", phase) : t("projects.phased.none"));
}

/** Makes the folder (and its facts file) the way the Swift app does; a failure is shown, nothing is left half made on screen. */
export async function create(start: "project" | "lead" | "supplement", parent?: Project) {
  const facts: Facts = {
    ...emptyFacts(),
    // A lead is named by its customer, so it gets a first one to rename.
    customer: parent?.customer || (start === "lead" ? t("projects.folder.newCustomer") : ""),
    // A parent without a title is named by its number; with neither the title stays empty.
    title: start === "supplement" && (parent?.title || parent?.number) ? t("projects.supplementOf", parent?.title || parent?.number || "").trim() : "",
    kind: start === "supplement" ? t("projects.nachtrag") : "",
    phase: settings.get().form.phases[0] ?? "",
    lead: start === "lead",
    supplementTo: start === "supplement" ? (parent?.id ?? "") : "",
  };
  try {
    const result = await projectsCreate(rules(), { start, year: new Date().getFullYear(), facts });
    if ("error" in result) return void refused(result);
    const project = toProject(result.record);
    kept.set((s) => ({ list: [project, ...s.list] }));
    shown.set({ scope: "all" });
    openProject(project.id);
    notify(start === "lead" ? t("projects.created.lead") : t("projects.created.project"));
  } catch (error) {
    fail(t("projects.app.writeFailed", reason(error)));
  }
}

export function archive(id: string) {
  const project = find(id);
  if (!project) return;
  void changeWithUndo(id, { archived: !project.archived }, project.archived ? t("projects.archive.restored") : t("projects.archive.filed"));
}

export function addTask(id: string, title: string, status: Status = "open") {
  const project = find(id);
  if (project) void write(id, { tasks: [...project.tasks, { id: newId(), title, status }] });
}

export function setTask(projectId: string, taskId: string, next: Partial<Task>) {
  const project = find(projectId);
  return project ? write(projectId, { tasks: patch(project.tasks, taskId, next) }) : Promise.resolve(false);
}

export async function moveTask(projectId: string, taskId: string, status: Status) {
  const project = find(projectId);
  const task = project?.tasks.find((t) => t.id === taskId);
  if (!project || !task || task.status === status) return;
  if (await setTask(projectId, taskId, { status }))
    notify(`„${task.title}“: ${STATUS.find(([s]) => s === status)![1]}`, () => setTask(projectId, taskId, { status: task.status }), {
      redo: () => setTask(projectId, taskId, { status }),
    });
}

export async function remove<K extends "tasks" | "milestones" | "times" | "material">(
  projectId: string,
  key: K,
  entryId: string,
) {
  const project = find(projectId);
  if (!project) return;
  const before = project[key] as { id: string }[];
  if (await write(projectId, { [key]: before.filter((e) => e.id !== entryId) } as Partial<Project>))
    notify(t("projects.entfernt"), () => write(projectId, { [key]: before } as Partial<Project>), {
      redo: () => write(projectId, { [key]: before.filter((e) => e.id !== entryId) } as Partial<Project>),
    });
}

/** The folder of the scheme that a role (offers out, trades, CAD …) is given; the project folder itself when the scheme gives none. */
export const roleFolder = (role: string) => settings.get().folder.roles[role] ?? "";

/** Puts a file back that was moved aside, and the other way round: the one step of a file's way out of a project and back. */
async function asideFile(id: string, entry: string): Promise<string | undefined> {
  const project = find(id);
  if (!project) return;
  const result = await projectsRemoveFile(rules(), refOf(project), entry);
  if ("error" in result && result.error) return void refused(result);
  await loadFiles(id);
  return "aside" in result ? result.aside : undefined;
}
const backFile = async (id: string, aside: string, entry: string) => {
  const project = find(id);
  if (!project) return false;
  if (refused(await projectsRestoreFile(rules(), refOf(project), aside, entry))) return false;
  await loadFiles(id);
  return true;
};

/** Copies files into a folder of the project ("" is the project folder). Taking it back moves the new files aside. */
export async function addFiles(id: string, files: File[], folder = "") {
  const project = find(id);
  if (!project) return;
  const known = new Set(project.files.map((file) => file.id));
  const result = await projectsAddFiles(rules(), refOf(project), folder, files);
  if ("error" in result && result.error) return void refused(result);
  if (!("files" in result)) return;
  setProject(id, { files: result.files });
  const added = result.files.filter((file) => !file.directory && !known.has(file.id));
  const asides = new Map<string, string>();
  const take = async () => {
    for (const file of added) {
      const aside = await asideFile(id, file.id);
      if (aside) asides.set(file.id, aside);
    }
  };
  const bring = async () => {
    for (const file of added) if (asides.has(file.id)) await backFile(id, asides.get(file.id)!, file.id);
  };
  notify(t("projects.file.added", added.length, folder || project.name), take, { redo: bring });
}

/** Moves a file of the project aside; taking it back brings it where it was. */
export async function removeFile(id: string, file: ProjectFile) {
  const aside = await asideFile(id, file.id);
  if (!aside) return;
  let current = aside;
  notify(t("projects.file.removed", file.name), () => backFile(id, current, file.id), {
    redo: async () => void (current = (await asideFile(id, file.id)) ?? current),
  });
}

/** Makes a folder (or a path of folders) in the project; taking it back removes what was made, when it is still empty. */
export async function addFolder(id: string, path: string) {
  const project = find(id);
  const name = path.trim().replace(/^\/+|\/+$/g, "");
  if (!project || !name) return;
  const result = await projectsAddFolder(rules(), refOf(project), name);
  if ("error" in result && result.error) return void refused(result);
  const made = "made" in result ? result.made : "";
  await loadFiles(id);
  if (!made) return;
  const away = async () => {
    const gone = await projectsRemoveFolder(rules(), refOf(project), made);
    if (refused(gone)) return false;
    await loadFiles(id);
    return true;
  };
  notify(t("projects.folder.added", name), away, { redo: async () => (await addFolder(id, name), false) });
}

/** Turns a lead into a numbered project of this year: its folder is renamed and moved to the root, the scheme's folders are laid in it. Taking it back makes it a lead again. */
export async function promote(id: string) {
  const lead = find(id);
  if (!lead || !lead.lead) return;
  const result = await projectsPromote(rules(), refOf(lead), new Date().getFullYear());
  if ("error" in result) return void refused(result);
  let now = result.record;
  const follow = async (record: ProjectRecord, from: string) => {
    shown.set((s) => ({ cards: s.cards.map((card) => (card === from ? record.id : card)) }));
    await loadProjects();
  };
  await follow(now, lead.id);
  notify(
    t("projects.promoted", now.name),
    async () => {
      const back = await projectsDemote(rules(), { name: now.name, lead: false }, lead.name);
      if ("error" in back) return void refused(back);
      await follow(back.record, now.id);
    },
    {
      redo: async () => {
        const again = await projectsPromote(rules(), { name: lead.name, lead: true }, new Date().getFullYear());
        if ("error" in again) return void refused(again);
        now = again.record;
        await follow(now, lead.id);
      },
    },
  );
}

/** Saves a project file into Downloads, or where the user chooses with `ask` (a browser downloads it). */
export async function saveFile(file: ProjectFile, ask = false) {
  const blob = await projectFileBlob(file);
  if (!blob) return fail(t("shell.liegtNichtMehrIn", file.name));
  await exportFile(file.name, blob, ask);
}

export const hours = (p: Project) => p.times.reduce((sum, t) => sum + t.hours, 0);

export const openTasks = () =>
  projects
    .get()
    .list.filter((p) => !p.archived)
    .flatMap((p) => p.tasks.filter((t) => t.status !== "done").map((task) => ({ project: p, task })))
    .sort((a, b) => (a.task.due ?? "9999").localeCompare(b.task.due ?? "9999"));

/** A date a project holds: a milestone, a task with a due day, or a date field of the project form. */
export type Dated = { project: Project; id: string; title: string; date: string; kind: string };

/** All the dates of the projects, soonest first: the form says which of its fields hold a date. */
export function dated(): Dated[] {
  const fields = [...new Map(settings.get().form.sections.flatMap((s) => s.fields).filter((f) => f.on && f.type === "date").map((f) => [f.id, f])).values()];
  return projects
    .get()
    .list.filter((p) => !p.archived)
    .flatMap((p) => [
      ...p.milestones.filter((s) => !s.done).map((s) => ({ project: p, id: s.id, title: s.title, date: s.date, kind: t("projects.kind.milestone") })),
      ...p.tasks
        .filter((task) => task.status !== "done" && task.due)
        .map((task) => ({ project: p, id: task.id, title: task.title, date: task.due!, kind: t("shell.assistantCard.kind.task") })),
      ...calendar
        .get()
        .events.filter((e) => e.start && [p.number, p.facts.customer || p.customer].some((word) => word.trim() && `${e.title} ${e.location ?? ""}`.toLowerCase().includes(word.trim().toLowerCase())))
        .map((e) => ({ project: p, id: `${e.id}/${p.id}`, title: e.title, date: e.start!.slice(0, 10), kind: t("shell.assistantCard.kind.appointment") })),
      ...fields
        .filter((f) => /^\d{4}-\d{2}-\d{2}/.test(p.values[f.id] ?? ""))
        .map((f) => ({ project: p, id: `${f.id}/${p.id}`, title: fieldName(f), date: p.values[f.id].slice(0, 10), kind: t("projects.kind.reminder") })),
    ])
    .sort((a, b) => a.date.localeCompare(b.date));
}

/** Checkout to a part of a project's material (sampling, cost estimate, order): the pieces join that part, with a way back. */
export function addMaterial(pieces: Piece[], projectId?: string, part?: MaterialPart) {
  const project = find(projectId ?? "");
  if (!project) return;
  const before = project.material;
  // A piece is an entry of a Stash dataset: its id is "<dataset>/<position>"; the cart names the dataset by its address in the Stash area.
  const added = pieces.flatMap((p) => {
    const [dataset, position] = [p.id.slice(0, p.id.lastIndexOf("/")), Number(p.id.slice(p.id.lastIndexOf("/") + 1))];
    return dataset && Number.isInteger(position) ? [{ place: `stash/${dataset}`, position, amount: p.amount }] : [];
  });
  // The same entry in the same part adds up, as the Swift cart does.
  const merged = new Map(before.map((line) => [line.id, line]));
  for (const line of added) {
    const id = lineId(line.place, line.position, part);
    const there = merged.get(id);
    merged.set(id, there ? { ...there, amount: there.amount + line.amount } : { id, ...line, part });
  }
  const lines = [...merged.values()];
  void change(project.id, { material: lines }).then((kept) => {
    if (kept)
      notify(part ? t("projects.amProjektTeil", label(project), t("projects.part." + part)) : t("projects.amProjekt", label(project)), () => change(project.id, { material: before }), {
        redo: () => change(project.id, { material: lines }),
      });
  });
}

/** The projects a checkout can go to. */
export const projectChoices = () =>
  projects
    .get()
    .list.filter((p) => !p.archived)
    .map((p) => ({ id: p.id, label: label(p) }));

registerProjects(projectChoices);
