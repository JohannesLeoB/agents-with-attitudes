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

type Store<S> = { get: () => S; set: (change: Change<S>) => void; use: () => S };

/** One store over a persisted view store and a data store that only lives in memory (what came through a bridge).
 * `get` and `use` return the two merged, memoised on the identity of both states (`merge` shapes the result, default a spread).
 * `set` sends the keys named in `dataKeys` to the data store (then calls `onData(before, after)`), every other key to the view store. */
export function joinStores<V extends object, D extends object, M extends object = V & D>(
  view: Store<V>,
  data: Store<D>,
  options: { dataKeys?: string[]; merge?: (view: V, data: D) => M; onData?: (before: D, after: D) => void } = {},
) {
  const { dataKeys = [], onData } = options;
  const merge = options.merge ?? ((v: V, d: D) => ({ ...v, ...d }) as unknown as M);
  let last: { view: V; data: D; merged: M } | undefined;
  const get = (): M => {
    const v = view.get();
    const d = data.get();
    if (last?.view !== v || last.data !== d) last = { view: v, data: d, merged: merge(v, d) };
    return last.merged;
  };
  return {
    get,
    use() {
      view.use();
      data.use();
      return get();
    },
    set(change: Partial<M> | ((state: M) => Partial<M>)) {
      const next: Record<string, unknown> = typeof change === "function" ? change(get()) : change;
      const screen = Object.fromEntries(Object.entries(next).filter(([key]) => !dataKeys.includes(key)));
      const kept = Object.fromEntries(Object.entries(next).filter(([key]) => dataKeys.includes(key)));
      if (Object.keys(screen).length) view.set(screen as Partial<V>);
      if (Object.keys(kept).length) {
        const before = data.get();
        data.set(kept as Partial<D>);
        onData?.(before, data.get());
      }
    },
  };
}

export const newId = () => crypto.randomUUID().slice(0, 8);

export const patch = <T extends { id: string }>(list: T[], id: string, change: Partial<T>) =>
  list.map((entry) => (entry.id === id ? { ...entry, ...change } : entry));
