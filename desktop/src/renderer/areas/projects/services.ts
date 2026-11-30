// What a project takes from the services it is linked to: its ClickUp list (tasks and milestones) and its Clockodo project (times). The link is an entry of the facts file's `links`
// ({service, kind: "tasks" | "time", id, name, origin, chosen}), as the Swift app writes it. Changes to tasks, milestones and times go to the service, then the project is read again.
import type { Failure } from "../../../shared/basics";
import type { ClickUpList, ClickUpStatus, ClickUpTask, ClockodoChoices, ClockodoEntry } from "../../../shared/connector_record";
import { connect } from "../../core/bridge";
import type { Milestone, Task, Time } from "./model";

export type Link = { service: string; kind: string; id: string; name: string; origin: string; chosen: string };
export const TASKS = "tasks";
export const TIME = "time";

const isLink = (value: unknown): value is Link =>
  !!value && typeof value === "object" && typeof (value as Link).kind === "string" && typeof (value as Link).id === "string" && typeof (value as Link).service === "string";
export const linkOf = (links: unknown[], kind: string): Link | undefined => links.find((link): link is Link => isLink(link) && link.kind === kind);
/** The link a choice makes, replacing the one of its kind. */
export const linked = (links: unknown[], service: string, kind: string, id: string, name: string): unknown[] => [
  ...links.filter((link) => !(isLink(link) && link.kind === kind)),
  { service, kind, id, name, origin: "chosen", chosen: new Date().toISOString() },
];

/** The statuses of each list, first to last. */
const statuses = new Map<string, ClickUpStatus[]>();

/** A status as the area knows it, from ClickUp's type of the status: open is open, custom is doing, done and closed are done. */
export function statusOf(type: string): Task["status"] {
  return type === "done" || type === "closed" ? "done" : type === "custom" ? "doing" : "open";
}

/** The list's status an area status stands for: the first of its type (done before closed), else a neighbour. */
export function nameOf(status: Task["status"], list: ClickUpStatus[]): string | undefined {
  const first = (...types: string[]) => types.map((type) => list.find((entry) => entry.type === type)).find(Boolean)?.status;
  if (status === "open") return first("open") ?? list[0]?.status;
  if (status === "done") return first("done", "closed") ?? list[list.length - 1]?.status;
  return first("custom") ?? first("open") ?? list[0]?.status;
}

const day = (ms: number) => {
  const date = new Date(ms);
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`;
};
/** The day as the moment ClickUp stores: noon, so no zone moves it to another day. */
const moment = (date: string) => new Date(`${date}T12:00:00`).getTime();

export type Fetched = { tasks: Task[]; milestones: Milestone[] };
export type Outcome<T> = { value: T } | Failure;

export async function fetchTasks(link: Link): Promise<Outcome<Fetched>> {
  const [found, list] = await Promise.all([connect<ClickUpTask[]>("clickup", "tasks", link.id), connect<ClickUpStatus[]>("clickup", "statuses", link.id)]);
  if ("error" in found) return found;
  if ("error" in list) return list;
  statuses.set(link.id, list.value);
  const tasks: Task[] = [];
  const milestones: Milestone[] = [];
  for (const task of found.value) {
    const status = statusOf(task.statusType);
    if (task.milestone) milestones.push({ id: task.id, title: task.name, date: task.due !== undefined ? day(task.due) : "", done: status === "done" });
    else tasks.push({ id: task.id, title: task.name, status, due: task.due !== undefined ? day(task.due) : undefined });
  }
  return { value: { tasks, milestones } };
}

export const clickupLists = (): Promise<Outcome<ClickUpList[]>> => connect<ClickUpList[]>("clickup", "lists");
export const clockodoChoices = (): Promise<Outcome<ClockodoChoices>> => connect<ClockodoChoices>("clockodo", "choices");

export async function fetchTimes(link: Link): Promise<Outcome<Time[]>> {
  const found = await connect<ClockodoEntry[]>("clockodo", "entries", Number(link.id));
  if ("error" in found) return found;
  return {
    value: found.value
      .sort((a, b) => b.start.localeCompare(a.start))
      .map((entry) => ({ id: String(entry.id), date: entry.start.slice(0, 10), hours: entry.seconds / 3600, text: entry.text })),
  };
}

/** The service a booking is made on (Clockodo's `services`); the first one until another is chosen. */
let service: number | undefined;
export const bookingService = () => service;
export const chooseService = (id: number) => void (service = id);

const failed = (...results: ({ error?: unknown } | Failure | { value: unknown })[]): Failure | undefined => results.find((result): result is Failure => "error" in result && !!result.error);

/** Brings a project's tasks, milestones and times from before to next: what is new is created, what changed is changed. Answers a refusal, or nothing when it all went through. */
export async function sync(links: unknown[], before: { tasks: Task[]; milestones: Milestone[]; times: Time[] }, next: Partial<{ tasks: Task[]; milestones: Milestone[]; times: Time[] }>): Promise<Failure | undefined> {
  const tasks = linkOf(links, TASKS);
  const time = linkOf(links, TIME);
  const unsupported: Failure = { error: { key: "projects.link.missing", args: [] } };
  const list = tasks ? statuses.get(tasks.id) ?? [] : [];
  const calls: Promise<Outcome<unknown>>[] = [];
  const known = (items: { id: string }[]) => new Set(items.map((item) => item.id));
  if (next.tasks || next.milestones) {
    if (!tasks) return unsupported;
    for (const [was, now] of [[before.tasks, next.tasks], [before.milestones, next.milestones]] as [(Task | Milestone)[], (Task | Milestone)[] | undefined][]) {
      if (!now) continue;
      const kept = known(now);
      for (const gone of was.filter((item) => !kept.has(item.id))) calls.push(connect("clickup", "deleteTask", gone.id));
      for (const item of now) {
        const old = was.find((entry) => entry.id === item.id);
        if (!old) {
          const due = "due" in item ? item.due : "date" in item ? item.date : undefined;
          calls.push(connect("clickup", "createTask", tasks.id, item.title, undefined, due ? moment(due) : undefined, !("status" in item)));
          continue;
        }
        if ("status" in item && "status" in old && item.status !== old.status) {
          const name = nameOf(item.status, list);
          if (!name) return unsupported;
          calls.push(connect("clickup", "setStatus", item.id, name));
        }
        if ("done" in item && "done" in old && item.done !== old.done) {
          const name = nameOf(item.done ? "done" : "open", list);
          if (!name) return unsupported;
          calls.push(connect("clickup", "setStatus", item.id, name));
        }
        const due = "due" in item ? item.due : "date" in item ? item.date : undefined;
        const was_ = "due" in old ? old.due : "date" in old ? old.date : undefined;
        if (due !== was_) calls.push(connect("clickup", "updateTask", item.id, { due: due ? moment(due) : null }));
        if (item.title !== old.title) calls.push(connect("clickup", "updateTask", item.id, { name: item.title }));
      }
    }
  }
  if (next.times) {
    if (!time) return unsupported;
    const had = known(before.times);
    const kept = known(next.times);
    for (const entry of before.times) if (!kept.has(entry.id)) calls.push(connect("clockodo", "remove", Number(entry.id)));
    for (const entry of next.times.filter((item) => !had.has(item.id))) {
      const chosen = service ?? (await clockodoChoices().then((found) => ("value" in found ? found.value.services[0]?.id : undefined)));
      if (chosen === undefined) return unsupported;
      const end = new Date();
      calls.push(connect("clockodo", "book", { project: Number(time.id), service: chosen, start: new Date(end.getTime() - entry.hours * 3_600_000).toISOString(), end: end.toISOString(), text: entry.text, billable: true }));
    }
  }
  return failed(...(await Promise.all(calls)));
}
