// The projects area's state. The projects are the Swift app's folders (in a plain browser, the sample world); both come through the bridge:
// loaded at start, every change written back into the project's facts file. Only what is on screen (scope, view, open cards) is kept by this app itself.
import {
  projectFileBlob,
  projectsAddFiles,
  projectsCreate,
  projectsFiles,
  projectsKeep,
  projectsList,
  projectsWrite,
  type Facts,
  type FolderRules,
  type ProjectFileEntry,
  type ProjectRecord,
  type ProjectRef,
} from "../../core/bridge";
import { exportFile } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import * as folderName from "../../../shared/folder_name";
import { emptyFacts } from "../../../shared/project_facts";
import { settings } from "../settings/model";
import { t } from "../../core/texts";

export type Status = "open" | "doing" | "done";
export type Task = { id: string; title: string; status: Status; due?: string };
export type Milestone = { id: string; title: string; date: string; done: boolean };
export type Time = { id: string; date: string; hours: number; text: string };
export type ProjectFile = ProjectFileEntry;
export type MaterialLine = { id: string; title: string; amount: number; unit: string; price?: number; origin: string };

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
  /** The facts as read from the facts file: what a write is measured against, and what the area does not show (note, links, cart). */
  facts: Facts;
};

export type View = "list" | "tiles" | "board";
export type Scope = "all" | "incomplete" | "tasks" | "dates" | "archive" | `phase:${string}`;

export const STATUS: [Status, string][] = [
  ["open", t("projects.status.open")],
  ["doing", t("projects.status.doing")],
  ["done", t("projects.status.done")],
];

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
    values: record.facts.fields,
    tasks: list(extras.tasks),
    milestones: list(extras.milestones),
    times: list(extras.times),
    files: list(extras.files),
    material: list(extras.material),
    archived: record.facts.archived,
    supplementTo: record.facts.supplementTo || undefined,
    lead: record.lead,
    facts: record.facts,
  };
}

const shown = createStore("projects.view", { scope: "all" as Scope, view: "list" as View, cards: [] as string[] });
const kept = createStore("projects.data", { list: [] as Project[] }, false);

export type ProjectsState = ReturnType<typeof shown.get> & ReturnType<typeof kept.get>;

let last: { shown: ReturnType<typeof shown.get>; kept: ReturnType<typeof kept.get>; merged: ProjectsState } | undefined;
function merged(): ProjectsState {
  const s = shown.get();
  const k = kept.get();
  if (last?.shown !== s || last.kept !== k) last = { shown: s, kept: k, merged: { ...s, ...k } };
  return last.merged;
}

/** The same calls as any store (get, use, set). */
export const projects = {
  get: merged,
  use() {
    shown.use();
    kept.use();
    return merged();
  },
  set(change: Partial<ProjectsState> | ((state: ProjectsState) => Partial<ProjectsState>)) {
    const { list: projectList, ...screen } = typeof change === "function" ? change(merged()) : change;
    if (Object.keys(screen).length) shown.set(screen);
    if (projectList) kept.set({ list: projectList });
  },
};

export const find = (id: string) => projects.get().list.find((p) => p.id === id);

const rules = (): FolderRules => {
  const { rootPattern, factsFile, leadFolder, folders } = settings.get().folder;
  return { rootPattern, factsFile, leadFolder, folders: folders as FolderRules["folders"] };
};
const refOf = (p: Pick<Project, "name" | "lead">): ProjectRef => ({ name: p.name, lead: !!p.lead });
const refused = (result: { error?: { key: string; args: string[] } }) => {
  if (!result.error) return false;
  notify(t(result.error.key, ...result.error.args));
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
  try {
    const { projects: records, problem } = await projectsList(rules());
    kept.set({ list: records.map(toProject) });
    if (problem) notify(t(problem.key, ...problem.args));
    await Promise.all(shown.get().cards.map(loadFiles));
  } catch (error) {
    notify(t("projects.app.readFailed", String(error)));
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

export const openProject = (id: string) => {
  shown.set((s) => ({ cards: [...s.cards.filter((c) => c !== id), id].slice(-6) }));
  void loadFiles(id);
};
export const closeProject = (id: string) => shown.set((s) => ({ cards: s.cards.filter((c) => c !== id) }));

/** The fields the facts file holds (values are its `fields`), and what only the sample world keeps or the services deliver. */
const FACT_KEYS = ["title", "customer", "kind", "phase", "archived", "supplementTo", "values"] as const;
const EXTRA_KEYS = ["tasks", "milestones", "times", "files", "material"] as const;

function factsAfter(before: Facts, next: Partial<Project>): Facts {
  const facts: Facts = { ...before };
  if (next.title !== undefined) facts.title = next.title;
  if (next.customer !== undefined) facts.customer = next.customer;
  if (next.kind !== undefined) facts.kind = next.kind;
  if (next.phase !== undefined) facts.phase = next.phase;
  if (next.archived !== undefined) facts.archived = next.archived;
  if (next.supplementTo !== undefined) facts.supplementTo = next.supplementTo;
  if (next.values !== undefined) facts.fields = next.values;
  return facts;
}

/** Shows the change at once and writes it; a refused write puts the old values back. Resolves to whether it was kept. */
export async function change(id: string, next: Partial<Project>): Promise<boolean> {
  const before = find(id);
  if (!before) return false;
  if ("number" in next || "name" in next) {
    notify(t("projects.app.fromFolder"));
    return false;
  }
  const facts = FACT_KEYS.some((key) => key in next) ? factsAfter(before.facts, next) : undefined;
  const extras = Object.fromEntries(EXTRA_KEYS.filter((key) => key in next).map((key) => [key, next[key]]));
  setProject(id, { ...next, ...(facts ? { facts } : {}) });
  try {
    const results = await Promise.all([
      facts ? projectsWrite(rules(), refOf(before), before.facts, facts) : {},
      Object.keys(extras).length ? projectsKeep(refOf(before), extras) : {},
    ]);
    if (!results.map(refused).some(Boolean)) return true;
  } catch (error) {
    notify(t("projects.app.writeFailed", String(error)));
  }
  const old = Object.fromEntries(Object.keys(next).map((key) => [key, before[key as keyof Project]]));
  setProject(id, { ...old, facts: before.facts });
  return false;
}

/** A change that says what happened and can be taken back. */
export async function changeWithUndo(id: string, next: Partial<Project>, said: string) {
  const before = find(id);
  if (!before) return;
  const old = Object.fromEntries(Object.keys(next).map((key) => [key, before[key as keyof Project]]));
  if (await change(id, next)) notify(said, () => void change(id, old));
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
    title: start === "supplement" ? t("projects.supplementOf", parent?.title ?? "").trim() : "",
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
    notify(t("projects.app.writeFailed", String(error)));
  }
}

export function archive(id: string) {
  const project = find(id);
  if (!project) return;
  void changeWithUndo(id, { archived: !project.archived }, project.archived ? t("projects.archive.restored") : t("projects.archive.filed"));
}

export function addTask(id: string, title: string, status: Status = "open") {
  const project = find(id);
  if (project) void change(id, { tasks: [...project.tasks, { id: newId(), title, status }] });
}

export function setTask(projectId: string, taskId: string, next: Partial<Task>) {
  const project = find(projectId);
  return project ? change(projectId, { tasks: patch(project.tasks, taskId, next) }) : Promise.resolve(false);
}

export async function moveTask(projectId: string, taskId: string, status: Status) {
  const project = find(projectId);
  const task = project?.tasks.find((t) => t.id === taskId);
  if (!project || !task || task.status === status) return;
  if (await setTask(projectId, taskId, { status }))
    notify(`„${task.title}“: ${STATUS.find(([s]) => s === status)![1]}`, () => void setTask(projectId, taskId, { status: task.status }));
}

export async function remove<K extends "tasks" | "milestones" | "times" | "files" | "material">(
  projectId: string,
  key: K,
  entryId: string,
) {
  const project = find(projectId);
  if (!project) return;
  const before = project[key] as { id: string }[];
  if (await change(projectId, { [key]: before.filter((e) => e.id !== entryId) } as Partial<Project>))
    notify(t("projects.entfernt"), () => void change(projectId, { [key]: before } as Partial<Project>));
}

/** Puts files into a folder of the project. The app does not copy into the real folders yet: it says so. */
export async function addFiles(id: string, files: File[], folder: string) {
  const project = find(id);
  if (!project) return;
  const result = await projectsAddFiles(refOf(project), folder, files);
  if ("error" in result && result.error) return void refused(result);
  if ("files" in result) setProject(id, { files: result.files });
}

/** Saves a project file into Downloads (a browser downloads it). */
export async function saveFile(file: ProjectFile) {
  const blob = await projectFileBlob(file);
  if (!blob) return notify(t("shell.liegtNichtMehrIn", file.name));
  await exportFile(file.name, blob);
}

export const hours = (p: Project) => p.times.reduce((sum, t) => sum + t.hours, 0);

export const openTasks = () =>
  projects
    .get()
    .list.filter((p) => !p.archived)
    .flatMap((p) => p.tasks.filter((t) => t.status !== "done").map((task) => ({ project: p, task })))
    .sort((a, b) => (a.task.due ?? "9999").localeCompare(b.task.due ?? "9999"));
