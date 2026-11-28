import { useSyncExternalStore } from "react";

export function createStore<S extends object>(key: string, initial: S) {
  let state: S = { ...initial };
  try { state = { ...initial, ...JSON.parse(localStorage.getItem(key) ?? "{}") }; } catch (error) { console.warn(key, error); }
  const listeners = new Set<() => void>();
  return {
    get: () => state,
    set(change: Partial<S> | ((s: S) => Partial<S>)) {
      state = { ...state, ...(typeof change === "function" ? change(state) : change) };
      localStorage.setItem(key, JSON.stringify(state));
      listeners.forEach(l => l());
    },
    use: () => useSyncExternalStore(l => { listeners.add(l); return () => listeners.delete(l); }, () => state),
  };
}

export type Toast = { id: number; text: string; undo?: () => void; action?: string };

let toasts: Toast[] = [];
const watchers = new Set<() => void>();
const publish = (next: Toast[]) => { toasts = next; watchers.forEach(w => w()); };

export function dismiss(id: number) { publish(toasts.filter(x => x.id !== id)); }

export function notify(text: string, undo?: () => void, seconds = undo ? 6 : 3, action = "Rückgängig") {
  const id = Date.now() + Math.random();
  publish([...toasts, { id, text, undo, action }]);
  setTimeout(() => dismiss(id), seconds * 1000);
  return id;
}

export function undoLast() {
  const last = [...toasts].reverse().find(x => x.undo);
  if (last) { last.undo!(); dismiss(last.id); }
}

export const useToasts = () => useSyncExternalStore(w => { watchers.add(w); return () => watchers.delete(w); }, () => toasts);
