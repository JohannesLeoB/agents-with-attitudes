import { useSyncExternalStore } from "react";
import { t } from "./texts";

export type Notice = { id: number; text: string; undo?: () => void; action: string };

const UNDO_DEPTH = 50;
let notices: Notice[] = [];
const history: { id: number; undo: () => void }[] = [];
const listeners = new Set<() => void>();
let counter = 0;

const publish = (next: Notice[]) => {
  notices = next;
  listeners.forEach((listener) => listener());
};

export const dismiss = (id: number) => publish(notices.filter((notice) => notice.id !== id));

/** The one way to report something. With `undo`, the same step is also reachable with ⌘Z after the notice is gone. */
export function notify(text: string, undo?: () => void, options: { seconds?: number; action?: string } = {}) {
  const id = ++counter;
  const { seconds = undo ? 6 : 3, action = t("shell.action.undo") } = options;
  if (undo) {
    history.push({ id, undo });
    if (history.length > UNDO_DEPTH) history.shift();
  }
  publish([...notices.slice(-2), { id, text, undo: undo && (() => run(id)), action }]);
  window.setTimeout(() => dismiss(id), seconds * 1000);
  return id;
}

function run(id: number) {
  const at = history.findIndex((step) => step.id === id);
  if (at < 0) return;
  const [step] = history.splice(at, 1);
  dismiss(id);
  step.undo();
}

export function undoLast() {
  const last = history[history.length - 1];
  if (last) run(last.id);
  else notify(t("shell.nichtsRuckgangigZuMachen"));
}

export const useNotices = () =>
  useSyncExternalStore(
    (listener) => {
      listeners.add(listener);
      return () => void listeners.delete(listener);
    },
    () => notices,
  );
