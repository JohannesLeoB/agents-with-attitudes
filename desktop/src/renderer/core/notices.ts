import { useSyncExternalStore } from "react";
import { place } from "./navigate";
import { t } from "./texts";
import { token } from "./token";

export type Notice = { id: number; text: string; undo?: () => void; action: string; fail?: boolean };

/** What one undoable gesture carries: the way back and the way forward again. A redo that returns false has put its own step in place. */
export type Step = { undo: () => unknown; redo?: () => unknown };

type Entry = Step & { id: number; area: string };

let notices: Notice[] = [];
// Every area has its own steps: ⌘Z in one area never touches another's. No depth is capped.
const done: Entry[] = [];
const undone: Entry[] = [];
const listeners = new Set<() => void>();
let counter = 0;

const publish = (next: Notice[]) => {
  notices = next;
  listeners.forEach((listener) => listener());
};

export const dismiss = (id: number) => publish(notices.filter((notice) => notice.id !== id));

const seconds = (name: string) => token(`--motion-duration-${name}`) / 1000;

type Options = { seconds?: number; action?: string; redo?: () => unknown };

/**
 * The one way to report something. With `undo`, the same step stays reachable with ⌘Z in the area it happened in
 * after the notice is gone; with `redo` it is reachable again with ⌘⇧Z.
 */
export function notify(text: string, undo?: () => unknown, options: Options = {}) {
  const id = ++counter;
  const { action = t("shell.action.undo") } = options;
  const lasts = options.seconds ?? seconds(undo ? "toastUndo" : "toast");
  if (undo) done.push({ id, area: place.get().area, undo, redo: options.redo });
  publish([...notices, { id, text, undo: undo && (() => run(id)), action }]);
  window.setTimeout(() => dismiss(id), lasts * 1000);
  return id;
}

/** A failure stays on screen until the user closes it. */
export function fail(text: string) {
  const id = ++counter;
  publish([...notices, { id, text, action: t("shell.action.dismiss"), fail: true }]);
  return id;
}

function run(id: number) {
  const at = done.findIndex((step) => step.id === id);
  if (at < 0) return;
  const [step] = done.splice(at, 1);
  dismiss(id);
  void step.undo();
  if (step.redo) undone.push(step);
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
  void Promise.resolve(step.redo!()).then((again) => again !== false && done.push(step));
}

export const useNotices = () =>
  useSyncExternalStore(
    (listener) => {
      listeners.add(listener);
      return () => void listeners.delete(listener);
    },
    () => notices,
  );
