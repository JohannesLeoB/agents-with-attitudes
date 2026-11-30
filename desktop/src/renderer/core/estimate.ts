// The estimator as the areas use it: estimates are made by the engine (src/shared/estimate) through one bridge call, kept in the ledger, and shown by the estimate card.
// This state only holds what is on screen: the estimates of the projects that were opened, and what the ledger has learned so far.
import { estimateCall } from "./bridge";
import { fail, notify } from "./notices";
import { createStore } from "./store";
import { sentence, t } from "./texts";
import type { Card, Override } from "../../shared/estimate/engine";
import type { OfferEntry, Position, Summary } from "../../shared/estimate/learning";
import type { Note } from "../../shared/estimate/notes";
import type { Reason } from "../../shared/estimate/types";

/** A note of the estimator as a sentence in the app's language. */
export const say = (note: Note) => sentence(note);

export type Stored = { sessionID: string; createdAt: string; card: Card };
export type Learning = { summary: Summary; pendingOffers: OfferEntry[]; pendingPositions: Position[]; learnedValues: Record<string, number> };

const state = createStore("estimate", { cards: {} as Record<string, Stored[]>, learning: undefined as Learning | undefined, working: false }, false);
export const estimates = state;

async function call<T>(op: string, args?: unknown): Promise<T | undefined> {
  const reply = await estimateCall<T>(op, args);
  if ("error" in reply) {
    fail(say(reply.error));
    return undefined;
  }
  return reply.value;
}

/** The estimates kept for a project, newest first. */
export async function loadCards(projectID: string) {
  const kept = await call<Stored[]>("cards", { projectID });
  if (kept) state.set((s) => ({ cards: { ...s.cards, [projectID]: kept } }));
}

export async function loadLearning() {
  const learning = await call<Learning>("learning");
  if (learning) state.set({ learning });
}

export type Request = { text: string; projectID?: string; override?: Override; origin?: string };

/** An estimate that is not kept: what the Draws variant would cost, as it is now. */
export async function preview(request: Request): Promise<Card | undefined> {
  return call<Card>("estimate", { ...request, keep: false });
}

/** An estimate that is kept in the ledger, and under the project when one is named. */
export async function make(request: Request): Promise<Card | undefined> {
  state.set({ working: true });
  try {
    const card = await call<Card>("estimate", { ...request, keep: true });
    if (card) {
      if (request.projectID) await loadCards(request.projectID);
      await loadLearning();
    }
    return card;
  } finally {
    state.set({ working: false });
  }
}

/** Reads the company's values again with the next estimate. */
export const refresh = () => call("refresh");

/** The estimate as a whole is too low or too high by a factor. The correction counts towards a candidate unless `learn` is off. */
export async function adjust(estimateID: string, factor: number, ground: string, reason: Reason, learn: boolean, projectID?: string) {
  if (await call("adjust", { estimateID, factor, ground, reason, learn })) {
    notify(t("estimate.noted"));
    await Promise.all([loadLearning(), projectID ? loadCards(projectID) : undefined]);
  }
}

/** What a base value of the kitchen model really was. */
export async function correct(estimateID: string, key: string, observed: number, note: string, reason: Reason, learn: boolean) {
  if (await call("correct", { estimateID, key, observed, note, reason, learn })) {
    notify(t("estimate.noted"));
    await loadLearning();
  }
}

export async function promote(candidateID: string) {
  if (await call("promote", { candidateID })) {
    notify(t("estimate.promoted"));
    await loadLearning();
  }
}

export async function promoteValue(candidateID: string) {
  if (await call("promoteValue", { candidateID })) {
    notify(t("estimate.promotedValue"));
    await loadLearning();
  }
}

export async function withdrawValue(key: string) {
  if (await call("withdrawValue", { key })) {
    notify(t("estimate.withdrawn"));
    await loadLearning();
  }
}

export async function confirmOffer(id: string) {
  if (await call("confirmOffer", { id })) {
    notify(t("estimate.confirmed"));
    await loadLearning();
  }
}

export async function confirmPosition(id: string) {
  if (await call("confirmPosition", { id })) {
    notify(t("estimate.confirmed"));
    await loadLearning();
  }
}

/** Takes in the company's incoming offers; the ones that teach something wait for the user's yes. */
export async function syncOffers() {
  const done = await call<{ state: "notSet" } | { state: "loaded"; report: { imported: number; skippedNoSignal: number; skippedDuplicate: number } }>("syncOffers");
  if (!done) return;
  if (done.state === "notSet") return void notify(t("estimate.offers.notSet"));
  notify(t("estimate.offers.synced", done.report.imported, done.report.skippedNoSignal, done.report.skippedDuplicate));
  await loadLearning();
}

/** What the learning list can do, as the chrome part takes it. */
export const learningActions = {
  promote: (candidateID: string) => void promote(candidateID),
  promoteValue: (candidateID: string) => void promoteValue(candidateID),
  withdraw: (key: string) => void withdrawValue(key),
  confirmOffer: (id: string) => void confirmOffer(id),
  confirmPosition: (id: string) => void confirmPosition(id),
  sync: () => void syncOffers(),
};

/** The projects an estimate can be kept under; the Projects area says which they are. */
let projectList: () => { id: string; label: string }[] = () => [];
export const registerProjects = (list: () => { id: string; label: string }[]) => void (projectList = list);
export const projectChoices = () => projectList();
