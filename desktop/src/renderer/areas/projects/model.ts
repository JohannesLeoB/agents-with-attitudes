import type { StoredFile } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import sample from "@world/sample_projects.json";
import { settings } from "../settings/model";
import { t } from "../../core/texts";

export type Status = "open" | "doing" | "done";
export type Task = { id: string; title: string; status: Status; due?: string };
export type Milestone = { id: string; title: string; date: string; done: boolean };
export type Time = { id: string; date: string; hours: number; text: string };
export type ProjectFile = StoredFile & { folder: string };
export type MaterialLine = { id: string; title: string; amount: number; unit: string; price?: number; origin: string };

export type Project = {
  id: string;
  number: string;
  customer: string;
  title: string;
  kind: string;
  phase: string;
  name: string;
  values: Record<string, string>;
  tasks: Task[];
  milestones: Milestone[];
  times: Time[];
  files: ProjectFile[];
  material: MaterialLine[];
  archived?: boolean;
  supplementTo?: string;
};

export type View = "list" | "tiles" | "board";
export type Scope = "all" | "incomplete" | "tasks" | "dates" | "archive" | `phase:${string}`;

export const STATUS: [Status, string][] = [
  ["open", t("projects.status.open")],
  ["doing", t("projects.status.doing")],
  ["done", t("projects.status.done")],
];

const folderName = (p: Pick<Project, "number" | "customer">) => `${p.number.replace("-", "_")}_${p.customer || t("projects.folder.newCustomer")}`;

const complete = (p: Omit<Project, "name" | "files" | "material">): Project => ({
  ...p,
  name: folderName(p),
  files: [],
  material: [],
});

export const projects = createStore("projects", {
  list: (sample.projects as unknown as Omit<Project, "name" | "files" | "material">[]).map(complete),
  scope: "all" as Scope,
  view: "list" as View,
  cards: [] as string[],
});
export type ProjectsState = ReturnType<typeof projects.get>;

export const find = (id: string) => projects.get().list.find((p) => p.id === id);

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

export const openProject = (id: string) =>
  projects.set((s) => ({ cards: [...s.cards.filter((c) => c !== id), id].slice(-6) }));
export const closeProject = (id: string) => projects.set((s) => ({ cards: s.cards.filter((c) => c !== id) }));

export const change = (id: string, next: Partial<Project>) =>
  projects.set((s) => ({
    list: patch(s.list, id, next).map((p) =>
      p.id === id && ("customer" in next || "number" in next) ? { ...p, name: folderName(p) } : p,
    ),
  }));

/** A change that says what happened and can be taken back. */
export function changeWithUndo(id: string, next: Partial<Project>, said: string) {
  const before = find(id);
  if (!before) return;
  const old = Object.fromEntries(Object.keys(next).map((key) => [key, before[key as keyof Project]]));
  change(id, next);
  notify(said, () => change(id, old));
}

export function setPhase(id: string, phase: string) {
  const project = find(id);
  if (!project || project.phase === phase) return;
  changeWithUndo(id, { phase }, phase ? t("projects.phased", phase) : t("projects.phased.none"));
}

function nextNumber(list: Project[]) {
  const year = new Date().getFullYear();
  const used = list.map((p) => Number(new RegExp(`^${year}-(\\d+)`).exec(p.number)?.[1] ?? 0));
  return `${year}-${String(Math.max(0, ...used) + 1).padStart(3, "0")}`;
}

export function create(start: "project" | "lead" | "supplement", parent?: Project) {
  const project = complete({
    id: newId(),
    number: start === "lead" ? "" : nextNumber(projects.get().list),
    customer: parent?.customer ?? "",
    title: start === "supplement" ? t("projects.supplementOf", parent?.title ?? "").trim() : "",
    kind: start === "supplement" ? t("projects.nachtrag") : "",
    phase: settings.get().form.phases[0] ?? "",
    values: {},
    tasks: [],
    milestones: [],
    times: [],
    supplementTo: parent?.id,
  });
  projects.set((s) => ({ list: [project, ...s.list], scope: "all" }));
  openProject(project.id);
  notify(start === "lead" ? t("projects.created.lead") : t("projects.created.project"), () => {
    closeProject(project.id);
    projects.set((s) => ({ list: s.list.filter((p) => p.id !== project.id) }));
  });
}

export function archive(id: string) {
  const project = find(id);
  if (!project) return;
  changeWithUndo(id, { archived: !project.archived }, project.archived ? t("projects.archive.restored") : t("projects.archive.filed"));
}

export function addTask(id: string, title: string, status: Status = "open") {
  const project = find(id);
  if (project) change(id, { tasks: [...project.tasks, { id: newId(), title, status }] });
}

export function setTask(projectId: string, taskId: string, next: Partial<Task>) {
  const project = find(projectId);
  if (project) change(projectId, { tasks: patch(project.tasks, taskId, next) });
}

export function moveTask(projectId: string, taskId: string, status: Status) {
  const project = find(projectId);
  const task = project?.tasks.find((t) => t.id === taskId);
  if (!project || !task || task.status === status) return;
  setTask(projectId, taskId, { status });
  notify(`„${task.title}“: ${STATUS.find(([s]) => s === status)![1]}`, () =>
    setTask(projectId, taskId, { status: task.status }),
  );
}

export function remove<K extends "tasks" | "milestones" | "times" | "files" | "material">(
  projectId: string,
  key: K,
  entryId: string,
) {
  const project = find(projectId);
  if (!project) return;
  const before = project[key] as { id: string }[];
  change(projectId, { [key]: before.filter((e) => e.id !== entryId) } as Partial<Project>);
  notify(t("projects.entfernt"), () => change(projectId, { [key]: before } as Partial<Project>));
}

export const hours = (p: Project) => p.times.reduce((sum, t) => sum + t.hours, 0);

export const openTasks = () =>
  projects
    .get()
    .list.filter((p) => !p.archived)
    .flatMap((p) => p.tasks.filter((t) => t.status !== "done").map((task) => ({ project: p, task })))
    .sort((a, b) => (a.task.due ?? "9999").localeCompare(b.task.due ?? "9999"));
