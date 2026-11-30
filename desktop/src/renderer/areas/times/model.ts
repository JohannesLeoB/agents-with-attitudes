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

/** The newest read: an answer that comes after a newer read was asked for (the period was switched quickly) is dropped. */
let latest = 0;

/** Reads the period's entries, the choices and the clock. */
export async function load() {
  const mine = ++latest;
  if (!isConnected("clockodo")) return times.set({ entries: [], clock: null, loaded: true, failed: false });
  const { period } = times.get();
  const [report, choices, clock] = await Promise.all([
    connect<Entry[]>("clockodo", "report", period),
    times.get().choices ? Promise.resolve({ value: times.get().choices! }) : connect<ClockodoChoices>("clockodo", "choices"),
    connect<Clock | null>("clockodo", "clock"),
  ]);
  if (mine !== latest) return;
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

/** Like DurationText.seconds of the Swift app ("1:30" is hours and minutes, a number with min, m, std or h is that unit, a comma is a decimal point), with one difference: a bare number is minutes ("90" is 1:30), as short entries are what gets booked. "1,5" is an hour and a half. */
export function seconds(text: string): number | undefined {
  const clean = text.trim().toLowerCase().replace(",", ".");
  if (!clean) return undefined;
  const positive = (value: number) => (Math.round(value) > 0 ? Math.round(value) : undefined);
  const number = (part: string) => (part.trim() !== "" && Number.isFinite(Number(part)) ? Number(part) : undefined);
  const parts = clean.split(":");
  if (parts.length === 2) {
    const [hours, minutes] = [number(parts[0]), number(parts[1])];
    if (hours !== undefined && minutes !== undefined) return positive(hours * 3600 + minutes * 60);
  }
  for (const [suffix, unit] of [["min", 60], ["m", 60], ["std", 3600], ["h", 3600]] as const) {
    if (!clean.endsWith(suffix)) continue;
    const value = number(clean.slice(0, -suffix.length));
    return value === undefined ? undefined : positive(value * unit);
  }
  const value = number(clean);
  if (value === undefined) return undefined;
  // A bare number with a decimal point is hours ("1,5"), a whole number is minutes ("90").
  return positive(Number.isInteger(value) ? value * 60 : value * 3600);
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

/** Removes an entry and keeps a copy: the undo books it again, the same customer, project, service, start and length. */
export async function remove(entry: Entry) {
  if (refused(await connect("clockodo", "remove", entry.id))) return;
  const again = async () => {
    const end = new Date(new Date(entry.start).getTime() + entry.seconds * 1000);
    const result = await connect("clockodo", "book", { project: entry.project, customer: entry.customer, service: entry.service, start: entry.start, end: end.toISOString(), text: entry.text, billable: entry.billable });
    if (!refused(result)) await load();
  };
  notify(t("projects.entfernt"), again);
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
