import { get, set } from "idb-keyval";
import { useSyncExternalStore } from "react";

type Change<S> = Partial<S> | ((state: S) => Partial<S>);

const hydrations: (() => Promise<void>)[] = [];
const flushes = new Set<() => Promise<void>>();

/** Reads every store from disk once, before the first render. */
export const hydrate = () => Promise.all(hydrations.map((load) => load()));

export const flush = () => Promise.all([...flushes].map((write) => write()));

/** A piece of app state that survives a restart. Stored in IndexedDB, so it also holds files and large lists.
 * With `persist` false it only lives in memory: the state's truth is elsewhere and is loaded at start. */
export function createStore<S extends object>(key: string, initial: S, persist = true) {
  let state = initial;
  let timer: number | undefined;
  const listeners = new Set<() => void>();

  const write = async () => {
    window.clearTimeout(timer);
    if (timer === undefined) return;
    timer = undefined;
    await set(key, state);
  };
  if (persist) {
    flushes.add(write);
    hydrations.push(async () => {
      const saved = await get<Partial<S>>(key);
      if (saved) state = { ...initial, ...saved };
    });
  }

  const subscribe = (listener: () => void) => {
    listeners.add(listener);
    return () => void listeners.delete(listener);
  };

  return {
    get: () => state,
    set(change: Change<S>) {
      state = { ...state, ...(typeof change === "function" ? change(state) : change) };
      if (persist) {
        window.clearTimeout(timer);
        timer = window.setTimeout(write, 150);
      }
      listeners.forEach((listener) => listener());
    },
    use: () => useSyncExternalStore(subscribe, () => state),
  };
}

export const newId = () => crypto.randomUUID().slice(0, 8);

export const patch = <T extends { id: string }>(list: T[], id: string, change: Partial<T>) =>
  list.map((entry) => (entry.id === id ? { ...entry, ...change } : entry));
