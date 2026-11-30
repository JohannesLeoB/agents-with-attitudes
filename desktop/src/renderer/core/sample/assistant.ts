// The assistant in a plain browser: no key, no server. A recorded conversation (acceptance/replay_assistant.json for the question about Huber's mail and
// offer, acceptance/world/assistant.json for what the recording adds so that every kind of block shows once) is replayed through the same events the
// main process sends, so the area is seen as it is when a model answers. Whatever the user asks, the recording answers; a card waits for its answer.
import world from "@world/assistant.json";
import pkg from "../../../../package.json";
import replay from "../../../../../acceptance/replay_assistant.json";
import type { AssistantEvent, Block, Conversation, ConversationSummary, Envelope, SearchHit, SourceRef, Turn } from "../../../shared/assistant_record";
import { fold } from "../../../shared/assistant_record";
import type { AssistantApi } from "../bridge";

const w = world;
const listeners = new Set<(envelope: Envelope) => void>();
const conversations = new Map<string, Conversation>();
const waiting = new Map<string, (accept: boolean) => void>();
let serial = 0;
const id = (prefix: string) => `${prefix}-${++serial}`;
const data = (type: string, text: string) => URL.createObjectURL(new Blob([text], { type }));
const host = (url: string) => new URL(url).host.replace(/^www\./, "");
const asWeb = (list: { url: string }[]): SourceRef[] => list.map((one) => ({ kind: "web", label: host(one.url), url: one.url }));

const source = {
  mail: { kind: "mail", label: w.mail, key: w.mailKey, sub: "m1" } as SourceRef,
  project: { kind: "projects", label: w.project.label, key: w.project.key } as SourceRef,
  work: { kind: "draws", label: w.work, key: w.work } as SourceRef,
  stash: { kind: "stash", label: w.stash.label, key: w.stash.dataset, sub: w.stash.position } as SourceRef,
};
const repo = pkg.repository;

type Card = Extract<Block, { type: "card" }>;
type Step = { delay: number; event: AssistantEvent } | { delay: number; hold: "stock" | "code"; card: Card };

/** The recorded answer as the events a model's turn makes, in the order it makes them. */
function recording(): Step[] {
  const steps: Step[] = [];
  const at = (delay: number, event: AssistantEvent) => steps.push({ delay, event });
  const block = (delay: number, made: Block) => at(delay, { type: "block", block: made });
  const stream = (blockId: string, text: string, pace = 16) => {
    for (let i = 0; i < text.length; i += 5) at(pace, { type: "delta", id: blockId, text: text.slice(i, i + 5) });
  };
  const step = (tool: string, label: string, sources: SourceRef[], seconds: number) => {
    const key = id("step");
    block(220, { type: "step", id: key, tool, label, state: "running" });
    block(520, { type: "step", id: key, tool, label, state: "done", seconds, sources, source: sources[0] });
  };
  const tools = replay.replay;
  const answers = replay.replay[3].answer!;

  const thought = id("think");
  block(100, { type: "thinking", id: thought, text: "", live: true });
  stream(thought, w.thought, 10);
  at(200, { type: "end", status: "running" });

  step("search_mail", (tools[0].tools![0].input as { pattern: string }).pattern, [source.mail], 0.4);
  step("search_projects", (tools[1].tools![0].input as { pattern: string }).pattern, [source.project], 0.3);
  step("read_work", w.work, [source.work], 0.2);
  step("search_stash", w.stash.search, [source.stash], 0.2);

  const searching = id("step");
  block(200, { type: "step", id: searching, tool: "web_search", label: w.search.query, state: "running" });
  const hits: SearchHit[] = answers.flatMap((part) => part.sources ?? []).map((one) => ({ url: one.url, title: one.title, site: host(one.url), age: w.search.age }));
  hits.push({ url: w.search.extra.url, title: w.search.extra.title, site: w.search.extra.site, age: w.search.extraAge });
  block(700, { type: "step", id: searching, tool: "web_search", label: w.search.query, state: "done", seconds: 0.9, sources: asWeb(hits.slice(0, 2)) });
  block(40, { type: "search", id: id("search"), query: w.search.query, hits });

  block(160, { type: "file", id: id("file"), name: w.csv.name, path: data("text/csv", w.csv.content), size: w.csv.content.length, mime: "text/csv" });
  block(160, { type: "file", id: id("file"), name: w.pdf.name, path: data("application/pdf", w.pdf.data), size: 48213, mime: "application/pdf" });
  block(160, { type: "image", id: id("image"), name: w.image.name, path: data("image/svg+xml", w.image.svg), alt: w.image.alt });

  const text = id("text");
  block(300, { type: "text", id: text, text: "" });
  const [first, second] = answers;
  stream(text, first.text);
  block(10, { type: "text", id: text, text: first.text, sources: asWeb(first.sources ?? []) });
  stream(text, second.text);
  block(10, { type: "text", id: text, text: first.text + second.text, sources: asWeb([...(first.sources ?? []), ...(second.sources ?? [])]) });
  stream(text, w.closing);
  block(200, { type: "code", id: id("code"), language: "json", title: w.code.title, text: JSON.stringify({ fields: w.code.fields }, null, 2) });

  steps.push({
    delay: 400, hold: "stock",
    card: { type: "card", id: id("card"), tool: "change_stock", title: w.stockCard.title, rows: [{ label: "item", value: w.stockCard.title }, { label: "quantity", value: w.stockCard.quantity }, { label: "reason", value: "project" }], state: "pending" },
  });
  block(300, { type: "issue", id: id("issue"), repo, number: w.issue.number, title: w.issue.title, state: "open", author: "assistant", labels: ["assistant", "bauauftrag"], body: w.issue.body, url: `https://github.com/${repo}/issues/${w.issue.number}`, comments: w.issue.comments });
  steps.push({
    delay: 400, hold: "code",
    card: {
      type: "card", id: id("card"), tool: "change_code", title: w.change.title, state: "pending",
      rows: [{ label: "repository", value: repo }, { label: "title", value: w.change.title }, { label: "lines", value: "+4 -1" }],
      diff: [{ path: w.change.path, created: false, before: w.change.before, after: w.change.after }],
    },
  });
  block(300, { type: "pull", id: id("pull"), repo, number: 113, title: w.change.title, branch: "assistant/change-m3x", base: "main", state: "open", url: `https://github.com/${repo}/pull/113`, files: 1, additions: 4, deletions: 1 });
  block(200, { type: "card", id: id("card"), tool: "create_issue_comment", title: w.failedComment.title, rows: [{ label: "repository", value: repo }, { label: "text", value: w.failedComment.text }], state: "failed", result: { key: "assistant.fail.github.403", args: [w.failedComment.result] } });
  const last = id("text");
  block(300, { type: "text", id: last, text: "" });
  stream(last, w.last);
  block(200, { type: "suggestions", id: id("suggestions"), items: answers[2].text.split("\n").filter((line) => line.startsWith(">> ")).map((line) => line.slice(3)) });
  at(100, { type: "end", status: "complete" });
  return steps;
}

const turnOf = (text: string): Turn => ({ id: id("turn"), at: Date.now(), text, mentions: [], attachments: [], area: "assistant", blocks: [], status: "running" });

function emit(conversation: string, turn: string, event: AssistantEvent) {
  const found = conversations.get(conversation);
  const mine = found?.turns.find((entry) => entry.id === turn);
  if (mine && found) {
    mine.blocks = fold(mine.blocks, event);
    if (event.type === "end") mine.status = event.status === "running" ? mine.status : event.status;
    found.updated = Date.now();
  }
  listeners.forEach((listener) => listener({ conversation, turn, event }));
}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));
const settled = (card: Card, accept: boolean): Card =>
  accept ? { ...card, state: "confirmed", result: card.tool === "change_stock" ? { key: "assistant.done.change_stock", args: [w.stockCard.title, "6", "4"] } : { key: "assistant.done.change_code", args: ["113", "assistant/change-m3x"] }, undo: card.tool === "change_stock" } : { ...card, state: "declined" };

/** Plays the recording as a turn. `quick` settles it at once, for the conversation that is already there when the app opens. */
async function play(conversation: string, turn: string, quick = false) {
  for (const step of recording()) {
    if (!quick) await sleep(step.delay);
    if ("event" in step) {
      emit(conversation, turn, step.event);
    } else {
      emit(conversation, turn, { type: "block", block: step.card });
      const accept = quick ? true : await new Promise<boolean>((resolve) => waiting.set(step.card.id, resolve));
      emit(conversation, turn, { type: "block", block: settled(step.card, accept) });
    }
  }
}

// The seeded conversations: the whole recording, a turn that ended in a refusal, and a short one.
function seed() {
  const first = turnOf(replay.steps.find((entry) => entry.do === "type")!.text!);
  const conversation: Conversation = { id: "sample-1", title: first.text, created: Date.now() - 3600_000, updated: Date.now() - 3000_000, pinned: true, area: "mail", mentions: [], turns: [first] };
  conversations.set(conversation.id, conversation);
  void play(conversation.id, first.id, true);
  const second = turnOf(w.refusal);
  second.blocks = [{ type: "notice", id: id("notice"), kind: "refusal", text: "" }];
  second.status = "refused";
  conversation.turns.push(second);
  const other = turnOf(w.other.question);
  other.blocks = [
    { type: "step", id: id("step"), tool: "search_stash", label: w.other.search, state: "done", seconds: 0.2, sources: [{ kind: "stash", label: w.other.source, key: "main", sub: "3" }] },
    { type: "text", id: id("text"), text: w.other.answer },
  ];
  other.status = "complete";
  conversations.set("sample-2", { id: "sample-2", title: other.text, created: Date.now() - 86400_000 * 2, updated: Date.now() - 86400_000 * 2, pinned: false, area: "stash", mentions: [], turns: [other] });
}
seed();

const summary = (conversation: Conversation): ConversationSummary => {
  const text = [...conversation.turns].reverse().flatMap((turn) => turn.blocks).find((entry) => entry.type === "text");
  return { id: conversation.id, title: conversation.title, created: conversation.created, updated: conversation.updated, pinned: conversation.pinned, area: conversation.area, preview: text?.type === "text" ? text.text.replace(/[*_`#>|]|-{2,}/g, "").replace(/\s+/g, " ").trim().slice(0, 140) : "", turns: conversation.turns.length, running: conversation.turns.some((turn) => turn.status === "running") };
};

export const api: AssistantApi = {
  async send(input) {
    const conversation: Conversation = (input.conversation && conversations.get(input.conversation)) || { id: id("sample-c"), title: input.text.slice(0, 60), created: Date.now(), updated: Date.now(), pinned: false, area: input.grounding.area, mentions: [], turns: [] };
    conversations.set(conversation.id, conversation);
    const turn = turnOf(input.text);
    turn.mentions = input.mentions;
    conversation.turns.push(turn);
    void play(conversation.id, turn.id);
    return { conversation: conversation.id, turn: turn.id };
  },
  async stop(conversation) {
    const open = conversations.get(conversation)?.turns.find((turn) => turn.status === "running");
    if (open) {
      for (const [card, resolve] of waiting) {
        resolve(false);
        waiting.delete(card);
      }
      emit(conversation, open.id, { type: "block", block: { type: "notice", id: id("notice"), kind: "stopped", text: "" } });
      emit(conversation, open.id, { type: "end", status: "stopped" });
    }
    return true;
  },
  async decide(card, accept) {
    waiting.get(card)?.(accept);
    waiting.delete(card);
    return true;
  },
  async undo(conversation, card) {
    for (const turn of conversations.get(conversation)?.turns ?? []) {
      const found = turn.blocks.find((entry) => entry.id === card);
      if (found?.type === "card") emit(conversation, turn.id, { type: "block", block: { ...found, state: "declined", undo: false, result: { key: "assistant.undone.change_stock", args: [w.stockCard.title, "4", "6"] } } });
    }
    return { said: { key: "assistant.undone.change_stock", args: [w.stockCard.title, "4", "6"] } };
  },
  async models() {
    return { models: w.models };
  },
  async keyState() {
    return { claude: "app", github: "app", mcp: {}, protected: true };
  },
  async setKey() {
    return {};
  },
  async check(kind) {
    return { ok: kind !== "claude", detail: kind === "claude" ? "no_key" : "sample" };
  },
  async list() {
    return [...conversations.values()].map(summary).sort((a, b) => Number(b.pinned) - Number(a.pinned) || b.updated - a.updated);
  },
  async read(conversation) {
    return structuredClone(conversations.get(conversation));
  },
  async change(conversation, edit) {
    const found = conversations.get(conversation);
    if (found) Object.assign(found, edit.title !== undefined ? { title: edit.title } : {}, edit.pinned !== undefined ? { pinned: edit.pinned } : {});
    return true;
  },
  async remove(conversation) {
    conversations.delete(conversation);
    return true;
  },
  async issues() {
    return w.issues;
  },
  onEvent(listener) {
    listeners.add(listener);
    return () => void listeners.delete(listener);
  },
  onAct() {
    return () => {};
  },
};
