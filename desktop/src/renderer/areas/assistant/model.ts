// The assistant's state. The main process runs the turns and keeps the conversations; this file keeps what the screen shows of them, folds the events
// of a running turn into blocks, builds what a question is grounded on (the area, what is open in it, the settings), and does what the main process asks
// of the app's own models (open an area at an entry, hand material to a checkout, edit a Draws work, draw a sheet).
import {
  assistantApi,
  fileURL,
  readWork,
  type ProjectRecord,
} from "../../core/bridge";
import { checkoutTargets, type Piece } from "../../core/checkout";
import { showFile } from "../../core/files";
import { fail } from "../../core/notices";
import { createStore, go, newId, place } from "../../core/store";
import { language, t } from "../../core/texts";
import { fold, type Conversation, type ConversationSummary, type Envelope, type Grounding, type KeyState, type Mention, type ModelEntry, type SourceRef, type Turn } from "../../../shared/assistant_record";
import { decodeVariant } from "../draws/model";
import * as edits from "../draws/edits";
import { planSvg } from "../draws/render";
import * as work from "../draws/work";
import { open as openAtom } from "../knowledge/model";
import { mail, openFolder, showMessage } from "../mail/model";
import { loadProjects, openProject, projects } from "../projects/model";
import { loadSettings, settings } from "../settings/model";
import { dataset, loadStash, openItem, stash, text as stashText } from "../stash/model";

/** What is only on screen: the conversation shown, the question being written, the files and mentions with it, and the panel that opens over other areas. */
export const view = createStore("assistant-view", { current: "", panel: false });
export const composer = createStore("assistant-composer", { text: "", mentions: [] as Mention[], files: [] as File[] }, false);
/** What came through the bridge, not kept between runs: the main process is the truth. */
export const data = createStore(
  "assistant-data",
  { list: [] as ConversationSummary[], threads: {} as Record<string, Conversation>, models: [] as ModelEntry[], keys: undefined as KeyState | undefined, modelError: "", loaded: false, issues: [] as { number: number; title: string }[] },
  false,
);

const api = () => assistantApi();

// ---------------------------------------------------------------------------------------------------------------------------------- what a question is grounded on

const unwrap = (path: string) => (path.startsWith("data:") || path.startsWith("blob:") ? path : fileURL(path));
/** Where a stored file or picture is served from. */
export const urlOf = unwrap;

function selection(): Grounding["selection"] {
  const area = place.get().area;
  if (area === "projects") {
    const id = projects.get().cards.at(-1);
    const found = projects.get().list.find((entry: ProjectRecord | { id: string }) => entry.id === id) as { id: string; name?: string; title?: string } | undefined;
    return found ? { kind: "project", key: found.id, name: found.name ?? found.title ?? found.id } : undefined;
  }
  if (area === "stash") {
    const d = dataset();
    const id = stash.get().cards.at(-1);
    const item = d.items.find((entry) => entry.id === id);
    return item ? { kind: "item", key: d.id, sub: item.id, name: stashText(d, item, "title") || item.id } : d.id ? { kind: "dataset", key: d.id, name: d.name } : undefined;
  }
  if (area === "draws") {
    const name = work.view.get().work;
    return name ? { kind: "work", key: name, name } : undefined;
  }
  if (area === "mail") {
    const open = mail.get().selected;
    const message = mail.get().messages.find((entry) => entry.id === open);
    return message ? { kind: "mail", key: `${message.inlet}|${message.folder}`, sub: message.uid, name: message.subject } : undefined;
  }
  return undefined;
}

export function grounding(): Grounding {
  const s = settings.get();
  const { rootPattern, factsFile, leadFolder, folders } = s.folder;
  return {
    area: place.get().area,
    selection: selection(),
    rules: { rootPattern, factsFile, leadFolder, folders },
    role: s.assistantRole,
    tone: s.assistantTone,
    repositories: s.assistantRepositories,
    model: s.assistantModel,
    profile: { name: s.profile.name, role: s.profile.role },
    company: s.company.name,
    language,
    ask: s.assistantAsk,
  };
}

// ---------------------------------------------------------------------------------------------------------------------------------- reading what the main process says

const patchThread = (id: string, change: (thread: Conversation) => Conversation) =>
  data.set((state) => (state.threads[id] ? { threads: { ...state.threads, [id]: change(state.threads[id]) } } : {}));

export async function reloadList() {
  try {
    data.set({ list: await api().list() });
  } catch (error) {
    fail(String((error as Error)?.message ?? error));
  }
}

/** The turn that is running, if any, in the conversation on screen. */
export const running = (thread: Conversation | undefined) => !!thread?.turns.some((turn) => turn.status === "running");

/** Events of a turn the screen does not know yet: the main process starts streaming before `send` has answered with the turn's id. They are kept and applied when the turn is on screen. */
const early: Envelope[] = [];

function onEvent(envelope: Envelope) {
  const thread = data.get().threads[envelope.conversation];
  if (!thread?.turns.some((entry) => entry.id === envelope.turn)) return void early.push(envelope);
  apply(envelope);
}

function apply({ conversation, turn, event }: Envelope) {
  patchThread(conversation, (thread) => ({
    ...thread,
    turns: thread.turns.map((entry) => {
      if (entry.id !== turn) return entry;
      const blocks = fold(entry.blocks, event);
      return event.type === "end" ? { ...entry, blocks, status: event.status === "running" ? entry.status : event.status } : { ...entry, blocks };
    }),
  }));
  if (event.type === "end" && event.status !== "running") {
    void reloadList();
    // What the assistant changed is read again, so every area shows it.
    void Promise.all([loadStash(), loadProjects(), loadSettings(false)]);
  }
}

let wired = false;
export async function loadAssistant() {
  if (!wired) {
    wired = true;
    api().onEvent(onEvent);
    api().onAct((request) => perform(request.kind, request.args));
  }
  await reloadList();
  void reloadModels();
  void reloadKeys();
  data.set({ loaded: true });
}

export async function reloadModels() {
  const found = await api().models();
  data.set({ models: found.models, modelError: found.error ? found.error.kind : "" });
}
export const reloadKeys = async () => data.set({ keys: await api().keyState() });

export async function openConversation(id: string) {
  view.set({ current: id });
  if (!id) return;
  const found = await api().read(id);
  if (found) data.set((state) => ({ threads: { ...state.threads, [id]: found } }));
}

export const newConversation = () => {
  view.set({ current: "" });
  composer.set({ text: "", mentions: [], files: [] });
};


// ---------------------------------------------------------------------------------------------------------------------------------- asking

const titleOf = (text: string) => text.split("\n")[0].trim().slice(0, 60);

/** Sends a question. The turn is on screen at once; the answer follows as events. */
export async function ask(text: string, mentions: Mention[] = [], files: File[] = []) {
  const question = text.trim();
  if (!question) return;
  const current = view.get().current;
  const bytes = await Promise.all(files.map(async (file) => ({ name: file.name, type: file.type, bytes: new Uint8Array(await file.arrayBuffer()) })));
  const kept = mentions.filter((mention) => question.includes(`@${mention.name}`));
  composer.set({ text: "", mentions: [], files: [] });
  try {
    const sent = await api().send({ conversation: current || null, text: question, mentions: kept, attachments: bytes, grounding: grounding() });
    const turn: Turn = { id: sent.turn, at: Date.now(), text: question, mentions: kept, attachments: files.map((file) => ({ id: newId(), name: file.name, type: file.type, size: file.size })), area: place.get().area, blocks: [], status: "running" };
    data.set((state) => {
      const have = state.threads[sent.conversation] ?? { id: sent.conversation, title: titleOf(question), created: Date.now(), updated: Date.now(), pinned: false, area: place.get().area, mentions: [], turns: [] };
      return { threads: { ...state.threads, [sent.conversation]: { ...have, turns: have.turns.some((entry) => entry.id === turn.id) ? have.turns : [...have.turns, turn] } } };
    });
    view.set({ current: sent.conversation });
    for (const envelope of early.splice(0).filter((one) => one.turn === sent.turn)) apply(envelope);
    void reloadList();
  } catch (error) {
    fail(t("assistant.error.send", String((error as Error)?.message ?? error)));
  }
}

export const stopCurrent = () => {
  const id = view.get().current;
  if (id) void api().stop(id);
};

export async function decide(card: string, accept: boolean) {
  patchThread(view.get().current, (thread) => ({
    ...thread,
    turns: thread.turns.map((turn) => ({ ...turn, blocks: turn.blocks.map((block) => (block.type === "card" && block.id === card ? { ...block, state: accept ? ("confirmed" as const) : ("declined" as const) } : block)) })),
  }));
  await api().decide(card, accept);
}

export async function undo(card: string) {
  const answer = await api().undo(view.get().current, card);
  if (answer.error) fail(t(answer.said.key, ...answer.said.args));
  void Promise.all([loadStash(), loadProjects(), loadSettings(false)]);
}

export const pin = (id: string, pinned: boolean) => void api().change(id, { pinned }).then(reloadList);
export const rename = (id: string, title: string) => {
  patchThread(id, (thread) => ({ ...thread, title: title.trim() }));
  void api().change(id, { title }).then(reloadList);
};
export async function remove(id: string) {
  await api().remove(id);
  data.set((state) => {
    const { [id]: _gone, ...rest } = state.threads;
    return { threads: rest };
  });
  if (view.get().current === id) view.set({ current: "" });
  await reloadList();
}

// ---------------------------------------------------------------------------------------------------------------------------------- mentions

export type Candidate = { id: string; mention: Mention; label: string; detail?: string; kind: Mention["kind"] };

const has = (needle: string, ...texts: (string | undefined)[]) => {
  const low = needle.toLowerCase();
  return !low || texts.some((entry) => entry?.toLowerCase().includes(low));
};

/** What an @ followed by `needle` can name: projects, Stash areas and entries, Draws works, issues of the configured repositories. */
export function candidates(needle: string): Candidate[] {
  const found: Candidate[] = [];
  for (const project of projects.get().list as { id: string; name: string; customer?: string }[])
    if (has(needle, project.name, project.customer, project.id)) found.push({ id: `project:${project.id}`, kind: "project", label: project.name, detail: project.customer, mention: { kind: "project", key: project.id, name: project.name, detail: project.customer } });
  for (const d of stash.get().datasets) {
    if (has(needle, d.name)) found.push({ id: `dataset:${d.id}`, kind: "dataset", label: d.name, mention: { kind: "dataset", key: d.id, name: d.name } });
    if (needle)
      for (const item of d.items.slice(0, 4000)) {
        const name = stashText(d, item, "title");
        if (name && has(needle, name)) found.push({ id: `item:${d.id}:${item.id}`, kind: "item", label: name, detail: d.name, mention: { kind: "item", key: d.id, sub: item.id, name, detail: d.name } });
      }
  }
  for (const entry of work.workState().works) if (has(needle, entry.name)) found.push({ id: `work:${entry.name}`, kind: "work", label: entry.name, mention: { kind: "work", key: entry.name, name: entry.name } });
  for (const message of mail.get().messages.slice(0, 4000)) {
    if (needle && has(needle, message.subject, message.from, message.address)) found.push({ id: `mail:${message.id}`, kind: "mail", label: message.subject, detail: message.from, mention: { kind: "mail", key: `${message.inlet}|${message.folder}`, sub: message.uid, name: message.subject, detail: message.from } });
    if (found.length > 400) break;
  }
  for (const project of projects.get().list as { id: string; name: string; files?: { name: string; folder: string; directory?: boolean }[] }[])
    for (const file of project.files ?? [])
      if (needle && !file.directory && has(needle, file.name)) found.push({ id: `file:${project.id}:${file.folder}/${file.name}`, kind: "file", label: file.name, detail: project.name, mention: { kind: "file", key: project.id, sub: `${file.folder ? file.folder + "/" : ""}${file.name}`, name: file.name, detail: project.name } });
  for (const issue of data.get().issues) if (has(needle, issue.title, String(issue.number))) found.push({ id: `issue:${issue.number}`, kind: "issue", label: `#${issue.number} ${issue.title}`, mention: { kind: "issue", key: String(issue.number), name: `#${issue.number}` } });
  // Each kind gets room, so that many projects do not push the mails and files out.
  const kinds = ["project", "dataset", "item", "work", "issue", "mail", "file"] as const;
  return kinds.flatMap((kind) => found.filter((entry) => entry.kind === kind).slice(0, 3)).slice(0, 10);
}

export async function loadIssues() {
  const repo = settings.get().assistantRepositories[0];
  if (!repo) return;
  try {
    data.set({ issues: await api().issues(repo) });
  } catch {
    data.set({ issues: [] });
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- opening a source

/** A click on a source opens its area at that entry; a web page or an issue opens in the browser; a file opens in its program. */
export function openSource(source: SourceRef) {
  switch (source.kind) {
    case "stash":
      go("stash");
      if (source.key) stash.set({ current: source.key });
      if (source.sub) openItem(source.sub);
      return;
    case "projects":
      go("projects");
      if (source.key) openProject(source.key);
      return;
    case "mail": {
      go("mail");
      const [inlet, folder] = (source.key ?? "").split("|");
      if (inlet && folder) openFolder(inlet, folder);
      if (source.sub)
        setTimeout(() => {
          const found = mail.get().messages.find((entry) => entry.inlet === inlet && entry.folder === folder && entry.uid === source.sub);
          if (found) showMessage(found.id);
        }, 400);
      return;
    }
    case "knowledge":
      if (source.key) openAtom(source.key);
      else go("knowledge");
      return;
    case "draws":
      go("draws");
      if (source.key) void work.openWork(source.key);
      return;
    case "file":
      if (source.url) void showFile("open", source.url);
      return;
    default:
      if (source.url) window.open(source.url, "_blank");
  }
}

// ---------------------------------------------------------------------------------------------------------------------------------- what the main process asks the app to do

type Args = Record<string, any>;

/** A refusal that carries its sentence: the main process puts it on the card as it is. */
const refusedWith = (key: string, ...args: string[]) => Object.assign(new Error(key), { said: { key, args } });

/** A work opened by name; the variant is the one with the letter, else the first. */
async function workOf(args: Args) {
  if (work.view.get().work !== args.work) await work.openWork(args.work);
  const raws = work.workState().raws;
  const index = Math.max(0, raws.findIndex((entry) => entry.letter === args.letter));
  return { raws, index };
}

async function perform(kind: string, args: unknown): Promise<unknown> {
  const a = args as Args;
  switch (kind) {
    case "open": {
      const area = a.area as string;
      if (area === "stash") openSource({ kind: "stash", label: "", key: a.key, sub: a.sub });
      else if (area === "projects") openSource({ kind: "projects", label: "", key: a.key });
      else if (area === "mail") openSource({ kind: "mail", label: "", key: a.key, sub: a.sub });
      else if (area === "knowledge") openSource({ kind: "knowledge", label: "", key: a.key });
      else if (area === "draws") openSource({ kind: "draws", label: "", key: a.key });
      else go(area);
      return true;
    }
    case "checkout_targets":
      return checkoutTargets().map((target) => ({ id: target.id, label: target.label, choices: target.choices?.() ?? [] }));
    case "checkout": {
      const target = checkoutTargets().find((entry) => entry.id === a.target);
      if (!target) throw refusedWith("assistant.fail.noTarget", String(a.target));
      const pieces: Piece[] = (a.pieces ?? []).map((piece: Args) => ({ id: newId(), title: piece.title, amount: piece.amount, unit: piece.unit ?? "", price: piece.price, values: [], origin: "assistant" }));
      target.run(pieces, a.choice);
      return target.label;
    }
    case "drawing": {
      const raws = (await readWork(a.work)) as edits.RawVariant[];
      const raw = raws.find((entry) => entry.letter === a.letter) ?? raws[0];
      if (!raw) throw refusedWith("assistant.fail.noVariant", String(a.work));
      decodeVariant(raw);
      return planSvg(raw, a.format ?? "");
    }
    case "draws":
      return editWork(a);
  }
  throw refusedWith("assistant.fail.unknownAct", kind);
}

/** The Draws edits, through the area's own functions and its undo line. */
/** What an edit of the assistant changed: the work before and after, so that its undo puts back exactly that and only while nothing came after it. */
const madeEdits = new Map<string, { before: edits.RawVariant[]; after: edits.RawVariant[] }>();
const remembered = (before: edits.RawVariant[]) => {
  const id = newId();
  madeEdits.set(id, { before, after: work.workState().raws });
  return id;
};

async function editWork(a: Args): Promise<{ result: string; work?: string; undoId?: string }> {
  if (a.op === "undo") {
    const made = madeEdits.get(a.undoId);
    if (!made || work.view.get().work !== a.work || work.workState().raws !== made.after) throw refusedWith("assistant.fail.workChanged", String(a.work));
    madeEdits.delete(a.undoId);
    work.apply(made.before);
    return { result: "undone" };
  }
  const { raws, index } = await workOf(a);
  if (a.op === "add_variant") {
    work.addVariant();
    return { result: "variant_added", work: a.work, undoId: remembered(raws) };
  }
  const zone = a.zone ?? 0;
  if (a.op === "add_cabinet") {
    const made = edits.insertCabinet(raws, index, zone, a.at ?? 1e6, a.width);
    if (made.variants === raws) throw refusedWith("assistant.fail.drawRefused");
    work.apply(made.variants);
    return { result: "cabinet_added", work: a.work, undoId: remembered(raws) };
  }
  const next =
    a.op === "set_width" ? edits.setWidth(raws, index, zone, a.index, a.width)
    : a.op === "set_measure" ? edits.setMeasure(raws, index, zone, a.index, a.key, a.value)
    : a.op === "remove_cabinet" ? edits.removeCabinet(raws, index, zone, a.index).variants
    : raws;
  if (next === raws) throw refusedWith("assistant.fail.drawNothing");
  work.apply(next);
  return { result: `${a.op}_done`, work: a.work, undoId: remembered(raws) };
}
