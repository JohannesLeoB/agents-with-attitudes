import { type ReactNode, useSyncExternalStore } from "react";
import { flushSync } from "react-dom";
import { printPage } from "./files";

let content: ReactNode = null;
const listeners = new Set<() => void>();

/** Puts the content on a print-only sheet and opens the system print dialog. */
export function print(sheet: ReactNode) {
  content = sheet;
  flushSync(() => listeners.forEach((listener) => listener()));
  void printPage();
}

export function Paper() {
  const sheet = useSyncExternalStore(
    (listener) => {
      listeners.add(listener);
      return () => void listeners.delete(listener);
    },
    () => content,
  );
  return <div className="paper">{sheet}</div>;
}
