// The Times area's state: the Clockodo entries of a period, the clock that may be running, and booking. Everything comes from and goes to Clockodo through the connection.
import type { Failure } from "../../../shared/basics";
import type { ClockodoChoices } from "../../../shared/connector_record";
import { connect } from "../../core/bridge";
import { isConnected, onConnectionsChange } from "../../core/connectors";
import { fail, notify } from "../../core/notices";
import { createStore } from "../../core/store";
import { t } from "../../core/texts";

export type Period = "today" | "week" | "month";
export const PERIODS: Period[] = ["today", "week", "month"];

/** One booked entry as the report gives it: names resolved, `seconds` booked. */
export type Entry = {
  id: number;
  customer: number;
  project?: number;
  service: number;
  text: string;
  start: string;
  seconds: number;
  billable: boolean;
  customerName: string;
  projectName: string;
  serviceName: string;
};
export type Clock = { id: number; customer?: number; project?: number; service?: number; text: string; since: string; billable: boolean };

type State = { period: Period; entries: Entry[]; choices?: ClockodoChoices; clock: Clock | null; loaded: boolean; failed: boolean; busy: boolean };

export const times = createStore<State>("times.data", { period: "today", entries: [], choices: undefined, clock: null, loaded: false, failed: false, busy: false }, false);
export const form = createStore("times.form", { project: "", service: "", duration: "", note: "", billable: true });

const refused = (result: Failure | { value: unknown }) => {
  if (!("error" in result)) return false;
  fail(t(result.error.key, ...result.error.args));
  return true;
};

/** Reads the period's entries, the choices and the clock. */
export async function load() {
  if (!isConnected("clockodo")) return times.set({ entries: [], clock: null, loaded: true, failed: false });
  const { period } = times.get();
  const [report, choices, clock] = await Promise.all([
    connect<Entry[]>("clockodo", "report", period),
    times.get().choices ? Promise.resolve({ value: times.get().choices! }) : connect<ClockodoChoices>("clockodo", "choices"),
    connect<Clock | null>("clockodo", "clock"),
  ]);
  if ("error" in report || "error" in choices) {
    times.set({ loaded: true, failed: true });
    return;
  }
  times.set({ entries: report.value, choices: choices.value, clock: "value" in clock ? clock.value : null, loaded: true, failed: false });
  const current = form.get();
  if (!current.service && choices.value.services[0]) form.set({ service: String(choices.value.services[0].id) });
}

onConnectionsChange(() => void load());

export function setPeriod(period: Period) {
  times.set({ period });
  void load();
}

/** "1:30", "1,5", "90m" or "1h 30m" as seconds; undefined when it is none of them. */
export function seconds(text: string): number | undefined {
  const value = text.trim().toLowerCase();
  let found = /^(\d+):(\d{1,2})$/.exec(value);
  if (found) return Number(found[1]) * 3600 + Number(found[2]) * 60;
  found = /^(?:(\d+)\s*h)?\s*(?:(\d+)\s*m(?:in)?)?$/.exec(value);
  if (found && (found[1] || found[2])) return Number(found[1] ?? 0) * 3600 + Number(found[2] ?? 0) * 60;
  found = /^(\d+(?:[.,]\d+)?)$/.exec(value);
  return found ? Math.round(Number(found[1].replace(",", ".")) * 3600) : undefined;
}

export const hours = (total: number) => (total / 3600).toLocaleString(undefined, { minimumFractionDigits: 0, maximumFractionDigits: 2 });
export const day = (entry: Entry) => entry.start.slice(0, 10);
export const total = (entries: Entry[]) => entries.reduce((sum, entry) => sum + entry.seconds, 0);

/** Books the duration ending now on the chosen project and service. */
export async function book() {
  const { project, service, duration, note, billable } = form.get();
  const length = seconds(duration);
  if (!project || !service || !length) return;
  times.set({ busy: true });
  const end = new Date();
  const result = await connect("clockodo", "book", { project: Number(project), service: Number(service), start: new Date(end.getTime() - length * 1000).toISOString(), end: end.toISOString(), text: note, billable });
  times.set({ busy: false });
  if (refused(result)) return;
  form.set({ duration: "", note: "" });
  notify(t("projects.time.booked", hours(length)));
  await load();
}

export async function remove(entry: Entry) {
  if (refused(await connect("clockodo", "remove", entry.id))) return;
  notify(t("projects.entfernt"));
  await load();
}

export async function startClock() {
  const { project, service, note, billable } = form.get();
  if (!project || !service) return;
  times.set({ busy: true });
  const result = await connect("clockodo", "clockStart", { project: Number(project), service: Number(service), text: note, billable });
  times.set({ busy: false });
  if (!refused(result)) await load();
}

export async function stopClock() {
  const { clock } = times.get();
  if (!clock) return;
  times.set({ busy: true });
  const result = await connect("clockodo", "clockStop", clock.id);
  times.set({ busy: false });
  if (!refused(result)) await load();
}
