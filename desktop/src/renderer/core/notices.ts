import type { Failure } from "../../shared/basics";
import { createStore, place } from "./store";
import { notifyShell } from "./bridge";
import { said, t } from "./texts";
import { token } from "./format";

/** What one notice on screen stands for: identical ones in a row merge into one with a count; `ids` are all of them, the newest `id` last. */
export type Notice = { id: number; ids: number[]; count: number; text: string; undo?: () => void; action: string; fail?: boolean };

type Single = { id: number; text: string; undo?: () => void; action: string; fail?: boolean };

/** What one undoable gesture carries: the way back and the way forward again. A redo that returns false has put its own step in place. */
export type Step = { undo: () => unknown; redo?: () => unknown };

type Entry = Step & { id: number; area: string };

/** What went wrong, as a sentence: without Electron's "Error invoking remote method …:" wrapper and the "Error:" prefixes of the main process. */
export const reason = (error: unknown) =>
  (error instanceof Error ? error.message : String(error))
    .replace(/^(\w*Error: )?Error invoking remote method '[^']*': /, "")
    .replace(/^(\w*Error: )+/, "");

let singles: Single[] = [];
const shown = createStore("notices", { list: [] as Notice[] }, false);
// Every area has its own steps: ⌘Z in one area never touches another's. No depth is capped.
const done: Entry[] = [];
const undone: Entry[] = [];
let counter = 0;
// While a step is undone or redone, the notices its own code files do not cut the redo line.
let replaying = 0;

/** Every notice stays; only the ones that read the same, one after the other, are shown as one with their number. */
const publish = (next: Single[]) => {
  singles = next;
  const merged: Notice[] = [];
  for (const single of next) {
    const last = merged[merged.length - 1];
    if (last && last.text === single.text && last.action === single.action && !!last.fail === !!single.fail) {
      last.ids.push(single.id);
      last.count++;
      last.id = single.id;
      last.undo = single.undo;
    } else merged.push({ ...single, ids: [single.id], count: 1 });
  }
  shown.set({ list: merged });
};

export const dismiss = (id: number) => publish(singles.filter((notice) => notice.id !== id));

/** Files a step in the area's undo line without a notice: a committed edit that is reachable with ⌘Z and ⌘⇧Z only. */
export function record(step: Step) {
  const id = ++counter;
  const area = place.get().area;
  if (!replaying) for (let at = undone.length - 1; at >= 0; at--) if (undone[at].area === area) undone.splice(at, 1);
  done.push({ ...step, id, area });
}

const seconds = (name: string) => token(`--motion-duration-${name}`) / 1000;

/** `own`: the area keeps this step in its own history; the notice only offers the same undo and files nothing here. */
type Options = { seconds?: number; action?: string; redo?: () => unknown; own?: boolean };

/**
 * The one way to report something. With `undo`, the same step stays reachable with ⌘Z in the area it happened in
 * after the notice is gone; with `redo` it is reachable again with ⌘⇧Z.
 */
export function notify(text: string, undo?: () => unknown, options: Options = {}) {
  const id = ++counter;
  const { action = t("shell.action.undo") } = options;
  const lasts = options.seconds ?? seconds(undo ? "toastUndo" : "toast");
  if (undo && !options.own) {
    const area = place.get().area;
    // A new gesture ends that area's redo line; a redo that files its own step must not cut its own chain.
    if (!replaying) for (let at = undone.length - 1; at >= 0; at--) if (undone[at].area === area) undone.splice(at, 1);
    done.push({ id, area, undo, redo: options.redo });
  }
  publish([...singles, { id, text, undo: undo && (options.own ? () => void undo() : () => run(id)), action }]);
  window.setTimeout(() => dismiss(id), lasts * 1000);
  return id;
}

/** Says the refusal an answer carries, if it carries one, and tells whether it did. */
export function refused(result: object): boolean {
  const error = (result as { error?: Failure["error"] }).error;
  if (!error) return false;
  fail(said(error));
  return true;
}

/** A failure stays on screen until the user closes it. */
export function fail(text: string) {
  const id = ++counter;
  // While the window is in the background the Mac says it too; the main process decides whether a notification is shown.
  if (!document.hasFocus()) void notifyShell(t("shell.notice.title"), text);
  publish([...singles, { id, text, action: t("shell.action.dismiss"), fail: true }]);
  return id;
}

function run(id: number) {
  const at = done.findIndex((step) => step.id === id);
  if (at < 0) return;
  const [step] = done.splice(at, 1);
  dismiss(id);
  const put = () => void (step.redo && undone.push(step));
  put();
  const back = (error: unknown) => {
    const kept = undone.indexOf(step);
    if (kept >= 0) undone.splice(kept, 1);
    done.splice(Math.min(at, done.length), 0, step);
    fail(t("shell.undoFailed", reason(error)));
  };
  replaying++;
  try {
    void Promise.resolve(step.undo()).catch(back).finally(() => void replaying--);
  } catch (error) {
    replaying--;
    back(error);
  }
}

const lastOf = (list: Entry[], area: string) => {
  for (let at = list.length - 1; at >= 0; at--) if (list[at].area === area) return at;
  return -1;
};

/** Takes back the last step of an area; true when there was one. */
export function undoLast(area = place.get().area) {
  const at = lastOf(done, area);
  if (at < 0) return void notify(t("shell.nichtsRuckgangigZuMachen"));
  run(done[at].id);
}

/** Does the last taken-back step of an area again. */
export function redoLast(area = place.get().area) {
  const at = lastOf(undone, area);
  if (at < 0) return void notify(t("shell.nothingToRedo"));
  const [step] = undone.splice(at, 1);
  const back = (error: unknown) => {
    undone.splice(Math.min(at, undone.length), 0, step);
    fail(t("shell.redoFailed", reason(error)));
  };
  replaying++;
  let result: Promise<unknown>;
  try {
    result = Promise.resolve(step.redo!());
  } catch (error) {
    replaying--;
    return back(error);
  }
  void result
    .then((again) => again !== false && done.push(step), back)
    .finally(() => void replaying--);
}

export const useNotices = () => shown.use().list;
