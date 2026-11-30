// The lock, as the Swift app's LockState: it locks after the delay the user chose, when the app is left (for "immediately"), and on demand.
// It opens with Touch ID where the Mac has it, else with the passcode the user set. The page shows nothing but the lock screen while it is shut.
import { lockCheck, lockState, lockTouch, tellShell } from "./bridge";
import { createStore } from "./store";
import { t } from "./texts";

export type LockPhase = "open" | "locked" | "touchID" | "touchIDFailed" | "password" | "passwordWrong";

/** How long a delay setting lets the app rest: "immediately" locks when the app is left, the others after that much time without input. */
const PAUSES: Record<string, { leaving: boolean; idle: number }> = {
  immediately: { leaving: true, idle: 60_000 },
  minute1: { leaving: false, idle: 60_000 },
  minutes5: { leaving: false, idle: 300_000 },
  minutes15: { leaving: false, idle: 900_000 },
};
/** The system's own sheets (Touch ID) take the focus for a moment after an unlock; leaving the app in that moment is no leaving. */
const GRACE = 1000;

const store = createStore("lock", { phase: "open" as LockPhase, touchID: false, passcode: false, wait: 0 }, false);
export const lock = { get: store.get, use: store.use };

let on = false;
let pause = PAUSES.immediately;
let lastInput = Date.now();
let openedAt: number | undefined;
let active = typeof document === "undefined" ? true : document.hasFocus();
let idleTimer: number | undefined;
let leavingTimer: number | undefined;
let attempt = 0;

const available = () => store.get().touchID || store.get().passcode;
/** The lock switch is on and there is something to unlock with. */
const engaged = () => on && available();
export const shut = () => store.get().phase !== "open";

const enter = (phase: LockPhase) => {
  if (store.get().phase === phase) return;
  store.set({ phase });
  tellShell({ locked: phase !== "open" });
};

/** What the Mac can unlock with is read again whenever it may have changed. With nothing to unlock with the main process has opened the app, and so does the page: no state is left that only a restart ends. */
export async function refresh() {
  const means = await lockState();
  store.set({ touchID: means.touchID, passcode: means.passcode });
  if (!means.touchID && !means.passcode && store.get().phase !== "open") opened();
  return means;
}

function arm() {
  window.clearTimeout(idleTimer);
  idleTimer = undefined;
  if (!engaged() || store.get().phase !== "open") return;
  const wait = Math.max(0, pause.idle - (Date.now() - lastInput));
  idleTimer = window.setTimeout(() => {
    if (!lockIfIdle()) arm();
  }, wait);
}

function lockIfIdle() {
  if (!engaged() || store.get().phase !== "open" || Date.now() - lastInput < pause.idle) return false;
  close();
  return true;
}

/** Shuts the app. A lock without a way to open it is not made. */
function close() {
  window.clearTimeout(idleTimer);
  window.clearTimeout(leavingTimer);
  leavingTimer = undefined;
  if (!available()) return;
  openedAt = undefined;
  attempt++;
  (document.activeElement as HTMLElement | null)?.blur();
  // Without Touch ID the passcode is the only way, so it is asked for at once.
  enter(store.get().touchID ? "locked" : "password");
}

/** Locks at once, whether the switch is on or not. */
export const lockNow = () => close();

function opened() {
  enter("open");
  lastInput = Date.now();
  openedAt = lastInput;
  arm();
  if (!active && on && pause.leaving) holdLeaving(GRACE);
}

/** The settings changed: the switch, the delay. */
export function configure(next: { on: boolean; delay: string }) {
  const delay = PAUSES[next.delay] ?? PAUSES.minute1;
  if (next.on === on && delay === pause) return;
  on = next.on;
  pause = delay;
  lastInput = Date.now();
  arm();
}

/** At the start: shut when the main process holds the app locked (it decided from the settings, and from a settings table it could not read it decides closed). */
export async function launch() {
  const means = await refresh();
  if (means.locked && available()) {
    attempt++;
    store.set({ phase: store.get().touchID ? "locked" : "password" });
  } else arm();
}

/** Input of the person: the idle time starts again, unless it has run out while nobody looked (the computer slept). */
export function touch() {
  if (store.get().phase !== "open" || lockIfIdle()) return;
  lastInput = Date.now();
}

function holdLeaving(wait: number) {
  window.clearTimeout(leavingTimer);
  leavingTimer = window.setTimeout(() => {
    leavingTimer = undefined;
    if (!active && on && store.get().phase === "open" && pause.leaving) close();
  }, Math.max(0, wait));
}

/** The app is left: for "immediately" that locks it, once the unlock's own sheet has gone. */
export function resign() {
  active = false;
  if (!on || store.get().phase !== "open" || !pause.leaving || !available()) return;
  if (openedAt !== undefined && Date.now() - openedAt < GRACE) holdLeaving(GRACE - (Date.now() - openedAt));
  else close();
}

/** The app is back: what ran out in the meantime locks now. */
export function arrive() {
  active = true;
  window.clearTimeout(leavingTimer);
  leavingTimer = undefined;
  void refresh().then(() => {
    if (!lockIfIdle()) arm();
  });
}

export async function useTouch() {
  const { phase, touchID } = store.get();
  if (!touchID || (phase !== "locked" && phase !== "touchIDFailed")) return;
  enter("touchID");
  const current = ++attempt;
  const outcome = await lockTouch(t("shell.lock.reason"));
  if (current !== attempt) return;
  if (outcome === "granted") opened();
  else if (outcome === "refused") enter("touchIDFailed");
  else {
    if (outcome === "unavailable") store.set({ touchID: false });
    enter(store.get().touchID ? "locked" : "password");
  }
}

export function usePassword() {
  if (!shut() || !store.get().passcode) return;
  attempt++;
  enter("password");
}

export function backToTouch() {
  attempt++;
  enter("locked");
}

/** The passcode as typed; right opens, wrong stays shut and says so. */
export async function submit(code: string) {
  if (!store.get().phase.startsWith("password")) return;
  const current = ++attempt;
  const result = await lockCheck(code);
  if (current !== attempt) return;
  if (result.ok) opened();
  else {
    store.set({ wait: result.wait });
    if (store.get().phase === "passwordWrong") tellShell({});
    store.set({ phase: "passwordWrong" });
  }
}
