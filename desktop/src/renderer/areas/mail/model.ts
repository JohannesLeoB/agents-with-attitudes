// The mail area's state. The mail is the Swift app's cache (in a plain browser, the sample world); both come through the bridge, read per folder.
// In the app a change goes to the server first (IMAP or Gmail) and then into the cache; a refused one changes nothing and says so.
// Only what is on screen (folder, open cards, drafts, filter) and which messages were filed to a project is kept by this app itself.
import type { Piece } from "../../core/checkout";
import type { Result } from "../../../shared/basics";
import type { Icon } from "../../chrome";
import {
  mailAccounts,
  mailBody,
  mailChange,
  mailFolders,
  mailMessages,
  mailSend,
  mailUnsend,
  onMailSendDone,
  type MailAccount,
  type MailBody,
  type MailFolder,
  type MailMessage,
} from "../../core/bridge";
import type { StoredFile } from "../../core/files";
import { dropFile, keepFile } from "../../core/files";
import { matchesItem } from "../../core/format";
import { fail, notify, reason } from "../../core/notices";
import { createStore, go, joinStores, newId, onTop, patch, without } from "../../core/store";
import { t } from "../../core/texts";
import { addressOf, type FolderRole } from "../../../shared/mail_record";
import { settings, undoSeconds } from "../settings/model";

export type Message = {
  /** Account, folder and the mail's own id: the same mail in two folders is two messages. */
  id: string;
  inlet: string;
  folder: string;
  /** The id the Swift app gives the mail (mail_message.id). */
  uid: string;
  from: string;
  address: string;
  /** The From header as written, with the name. */
  fromRaw: string;
  to: string;
  cc: string;
  bcc: string;
  /** The Reply-To header; empty when the mail has none. */
  replyTo: string;
  subject: string;
  snippet: string;
  /** The cached body as text (the text part, else the HTML as text), else the snippet. */
  body: string;
  /** The HTML part as the sender wrote it, shown in a frame; a plain-text mail has none. */
  html?: string;
  /** The inline images of the HTML by content id (data URLs). */
  images: Record<string, string>;
  /** ISO time of receivedAt; empty when the mail has none. */
  at: string;
  unread: boolean;
  flagged: boolean;
  attachments: (StoredFile & { path?: string; dataUrl?: string })[];
  projectId?: string;
};
export type Draft = {
  id: string;
  /** The account it is written from. */
  inlet?: string;
  to: string;
  cc?: string;
  bcc?: string;
  subject: string;
  html: string;
  attachments: StoredFile[];
};
export type Filter = "all" | "unread" | "flagged" | "attachments";

/** The time the screen counts from: the real time in the app, the sample world's in a browser. */
export let NOW = new Date();

/** A folder as the lanes show it: its name and mark come from its role, except a folder the user made. */
export type FolderView = { id: string; inlet: string; name: string; icon: Icon; empty: string; role: FolderRole; unseen: number };

const ICONS: Record<FolderRole, Icon> = {
  inbox: "inbox",
  sent: "sent",
  drafts: "docText",
  trash: "trash",
  spam: "junk",
  archive: "archive",
  starred: "flag",
  outbox: "send",
  later: "clock",
  all: "allMail",
  other: "tag",
};
const EMPTY: Record<FolderRole, string> = {
  inbox: "inbox",
  sent: "sent",
  drafts: "drafts",
  trash: "trash",
  spam: "spam",
  archive: "archive",
  starred: "starred",
  outbox: "outbox",
  later: "later",
  all: "all",
  other: "label",
};
const roleName = (folder: MailFolder) =>
  folder.role === "other"
    ? folder.name
    : folder.role === "outbox"
      ? t("mail.folder.outbox")
      : folder.role === "later"
        ? t("mail.later.folder")
        : t(`mail.role.${folder.role}`);

const viewOf = (inlet: string, folder: MailFolder): FolderView => ({
  id: folder.id,
  inlet,
  name: roleName(folder),
  icon: ICONS[folder.role],
  empty: EMPTY[folder.role],
  role: folder.role,
  unseen: folder.unseen,
});

type List = { messages: MailMessage[]; more: boolean };

/** Where a list sits: one per account and folder. */
const SEPARATOR = "\u001f";
const listKey = (inlet: string, folder: string) => inlet + SEPARATOR + folder;
const messageId = (raw: Pick<MailMessage, "inlet" | "folder" | "id">) => listKey(raw.inlet, raw.folder) + SEPARATOR + raw.id;
/** What a mail's body and its project are kept under: the same mail in two folders shares them. */
const mailKey = (inlet: string, uid: string) => inlet + SEPARATOR + uid;

const PAGE = 200;

/** What the screen shows and does: kept by this app. */
const view = createStore("mail.view", {
  inlet: "",
  folder: "",
  selected: "",
  cards: [] as string[],
  pinned: [] as string[],
  drafts: [] as Draft[],
  filter: "all" as Filter,
  tiles: false,
  /** The project a mail was filed to, by mailKey: an annotation of this app, not the mail's. */
  filed: {} as Record<string, string>,
});

/** What was read: accounts, folders, the lists loaded so far and the bodies opened. */
const data = createStore(
  "mail.data",
  {
    accounts: [] as MailAccount[],
    folders: {} as Record<string, MailFolder[]>,
    lists: {} as Record<string, List>,
    bodies: {} as Record<string, MailBody>,
  },
  false,
);

const bodyText = (body: MailBody | undefined) => body?.text ?? (body?.html ? plainText(body.html) : undefined);

const contentId = (cid: string) => cid.replace(/^cid:/i, "").replace(/^<|>$/g, "").toLowerCase();
const mentions = (html: string, cid: string) => html.toLowerCase().includes(["cid", contentId(cid)].join(String.fromCharCode(58)));
const dataSize = (url: string) => Math.floor(((url.split(",")[1] ?? "").length * 3) / 4);

/** What the mail carries: the attachments of its row, those its body lists besides, and the inline images the HTML does not show. */
function attachmentsOf(raw: MailMessage, body: MailBody | undefined): Message["attachments"] {
  const listed = [...raw.attachments];
  for (const a of body?.attachments ?? []) if (!listed.some((x) => x.id === a.id)) listed.push(a);
  const files: Message["attachments"] = listed.map((a) => ({ id: a.id, name: a.filename, size: a.sizeBytes, type: a.mimeType, path: body?.files[a.id] }));
  for (const [cid, dataUrl] of Object.entries(body?.images ?? {})) {
    if (body?.html && mentions(body.html, cid)) continue;
    const type = /^data:([^;,]+)/.exec(dataUrl)?.[1] ?? "";
    const name = contentId(cid) || cid;
    files.push({ id: "image-" + cid, name: /\.\w+$/.test(name) ? name : name + "." + (type.split("/")[1] ?? "img"), size: dataSize(dataUrl), type, dataUrl });
  }
  return files;
}

function toMessage(raw: MailMessage, body: MailBody | undefined, project: string | undefined): Message {
  return {
    id: messageId(raw),
    inlet: raw.inlet,
    folder: raw.folder,
    uid: raw.id,
    from: raw.sender || addressOf(raw.fromRaw) || raw.toRaw,
    address: addressOf(raw.fromRaw),
    fromRaw: raw.fromRaw,
    to: raw.toRaw,
    cc: raw.ccRaw,
    bcc: raw.bccRaw,
    replyTo: raw.replyToRaw.trim(),
    subject: raw.subject,
    snippet: raw.snippet,
    body: bodyText(body) ?? raw.snippet,
    html: body?.html?.trim() ? body.html : undefined,
    images: body?.images ?? {},
    at: raw.receivedAt === null ? "" : new Date(raw.receivedAt * 1000).toISOString(),
    unread: !raw.seen,
    flagged: raw.flags.includes("flagged"),
    attachments: attachmentsOf(raw, body),
    projectId: project,
  };
}

let last: { lists: unknown; bodies: unknown; filed: unknown; byId: Map<string, Message> } | undefined;
/** Every loaded mail once, by id (a mail in the starred list is the one in its own folder). */
function derived() {
  const { lists, bodies } = data.get();
  const { filed } = view.get();
  if (last && last.lists === lists && last.bodies === bodies && last.filed === filed) return last.byId;
  const byId = new Map<string, Message>();
  for (const list of Object.values(lists))
    for (const raw of list.messages) {
      const id = messageId(raw);
      if (!byId.has(id)) byId.set(id, toMessage(raw, bodies[mailKey(raw.inlet, raw.id)], filed[mailKey(raw.inlet, raw.id)]));
    }
  last = { lists, bodies, filed, byId };
  return byId;
}

const merge = (screen: ReturnType<typeof view.get>, read: ReturnType<typeof data.get>) => {
  const byId = derived();
  const list = read.lists[listKey(screen.inlet, screen.folder)];
  return {
    ...screen,
    accounts: read.accounts,
    folders: read.folders,
    messages: [...byId.values()],
    /** The messages of the folder on screen, in the order the Swift app lists them. */
    shown: (list?.messages ?? []).map((raw) => byId.get(messageId(raw))!),
    /** The folder on screen has older mail that is not loaded yet. */
    more: list?.more ?? false,
  };
};
/** The same calls as any store (get, use, set). */
export const mail = joinStores(view, data, { merge });
export type MailState = ReturnType<typeof mail.get>;

export const search = createStore("mail-search", { open: false, needle: "" });

const nothing: MailAccount = { id: "", provider: "", title: "", account: "", chosen: "" };
/** The account on screen, else the first. */
export const account = (): MailAccount => {
  const { accounts } = data.get();
  return accounts.find((a) => a.id === view.get().inlet) ?? accounts[0] ?? nothing;
};

/** The name a mail goes out under: the one chosen for the mailbox (SenderEngine.merged), else the profile's. */
export const senderName = (inlet: string) =>
  data.get().accounts.find((a) => a.id === inlet)?.chosen.trim() || settings.get().profile.name;

export const folderViews = (inlet: string): FolderView[] => (data.get().folders[inlet] ?? []).map((f) => viewOf(inlet, f));

const fallback: FolderView = { id: "", inlet: "", name: "", icon: "inbox", empty: "inbox", role: "inbox", unseen: 0 };
/** The folder on screen. */
export const currentFolder = (state: Pick<MailState, "inlet" | "folder">): FolderView =>
  folderViews(state.inlet).find((f) => f.id === state.folder) ?? { ...fallback, name: t("mail.role.inbox") };

const roleOf = (inlet: string, folder: string) => data.get().folders[inlet]?.find((f) => f.id === folder)?.role;
export const hasRole = (m: Pick<Message, "inlet" | "folder">, role: FolderRole) => roleOf(m.inlet, m.folder) === role;

export function visible(state: MailState, needle = ""): Message[] {
  const passes = (m: Message) =>
    state.filter === "all" ||
    (state.filter === "unread" ? m.unread : state.filter === "flagged" ? m.flagged : m.attachments.length > 0);
  return state.shown
    .filter(passes)
    .filter((m) => !needle.trim() || matchesItem(needle, m, m.from, m.subject, m.body));
}

const refused = (result: Result) => {
  if (!result.error) return false;
  fail(t(result.error.key, ...result.error.args));
  return true;
};

const failed = (error: unknown) => fail(t("mail.app.readFailed", reason(error)));

const fetchList = async (inlet: string, folder: string, count: number, offset = 0) => mailMessages(inlet, folder, offset, count);

/** Reads the first page of a folder, unless it is loaded. */
async function load(inlet: string, folder: string) {
  const key = listKey(inlet, folder);
  if (!inlet || !folder || data.get().lists[key]) return;
  const page = await fetchList(inlet, folder, PAGE);
  data.set((s) => ({ lists: { ...s.lists, [key]: page } }));
}

/** Reads accounts and folders, then the folder on screen and every account's inbox. */
export async function loadMail() {
  try {
    const { accounts, now, missing } = await mailAccounts();
    NOW = new Date(now);
    if (missing) fail(t("mail.app.noDatabase", missing));
    const folders = Object.fromEntries(await Promise.all(accounts.map(async (a) => [a.id, await mailFolders(a.id)] as const)));
    data.set({ accounts, folders, lists: {}, bodies: {} });
    const screen = view.get();
    let { inlet, folder } = screen;
    if (!folders[inlet]?.some((f) => f.id === folder)) {
      inlet = accounts[0]?.id ?? "";
      folder = folders[inlet]?.find((f) => f.role === "inbox")?.id ?? folders[inlet]?.[0]?.id ?? "";
    }
    view.set({ inlet, folder, selected: "", cards: screen.drafts.map((d) => d.id) });
    await Promise.all([load(inlet, folder), ...accounts.map((a) => load(a.id, folders[a.id]?.find((f) => f.role === "inbox")?.id ?? ""))]);
    const first = mail.get().shown[0];
    if (first) openMessage(first.id, false);
  } catch (error) {
    failed(error);
  }
}

/** Reads again what is loaded: the folder counts and every list to the length it has. */
async function refresh() {
  try {
    const { accounts, lists } = data.get();
    const folders = Object.fromEntries(await Promise.all(accounts.map(async (a) => [a.id, await mailFolders(a.id)] as const)));
    const pages = await Promise.all(
      Object.entries(lists).map(async ([key, list]) => {
        const [inlet, folder] = key.split(SEPARATOR);
        return [key, await fetchList(inlet, folder, Math.max(PAGE, list.messages.length))] as const;
      }),
    );
    data.set({ folders, lists: Object.fromEntries(pages) });
  } catch (error) {
    failed(error);
  }
}

/** Shows a folder, reading it when it was not loaded. */
export function openFolder(inlet: string, folder: string) {
  view.set({ inlet, folder });
  void load(inlet, folder).catch(failed);
}

/** Reads the next page of the folder on screen. */
export async function loadMore() {
  const { inlet, folder } = view.get();
  const key = listKey(inlet, folder);
  const list = data.get().lists[key];
  if (!list?.more) return;
  try {
    const page = await fetchList(inlet, folder, PAGE, list.messages.length);
    data.set((s) => ({ lists: { ...s.lists, [key]: { messages: [...list.messages, ...page.messages], more: page.more } } }));
  } catch (error) {
    failed(error);
  }
}

/** Reads the body of a mail once; its stored attachments come with it. */
async function loadBody(message: Message) {
  const key = mailKey(message.inlet, message.uid);
  if (data.get().bodies[key]) return;
  try {
    const body = await mailBody(message.inlet, message.uid);
    data.set((s) => ({ bodies: { ...s.bodies, [key]: body } }));
  } catch (error) {
    failed(error);
  }
}

/** Marks a mail read or unread, or flags it. A refusal (with a notice, unless `quiet`) changes nothing. */
async function change(message: Message, next: { unread?: boolean; flagged?: boolean }, quiet = false) {
  const result = await mailChange(message.inlet, message.folder, message.uid, {
    seen: next.unread === undefined ? undefined : !next.unread,
    flagged: next.flagged,
  });
  if (result.error) return void (quiet || refused(result));
  await refresh();
}

export const setRead = (message: Message, read: boolean) => change(message, { unread: !read });
export const setFlagged = (message: Message, flagged: boolean) => change(message, { flagged });

/** Files a mail under a project, or takes it out: a note of this app on the mail. */
export const fileTo = (message: Message, projectId: string | undefined) =>
  view.set((s) => {
    const filed = { ...s.filed };
    if (projectId) filed[mailKey(message.inlet, message.uid)] = projectId;
    else delete filed[mailKey(message.inlet, message.uid)];
    return { filed };
  });

/** A newly opened card replaces the unpinned one; drafts and pinned cards stay. */
const stacked = (state: Pick<MailState, "cards" | "pinned" | "drafts">, id: string) => [
  ...state.cards.filter((c) => c !== id && (state.pinned.includes(c) || state.drafts.some((d) => d.id === c))),
  id,
];

/** Opens a mail on a card and reads its body; it marks the mail read unless `read` is false (the first mail shown at start stays as it was). */
export function openMessage(id: string, read = true) {
  view.set((state) => ({ selected: id, cards: stacked(state, id) }));
  const message = mail.get().messages.find((m) => m.id === id);
  if (!message) return;
  void loadBody(message);
  if (read && message.unread) void change(message, { unread: false }, true);
}

export function showMessage(id: string) {
  const message = mail.get().messages.find((m) => m.id === id);
  if (!message) return;
  view.set({ inlet: message.inlet, folder: message.folder, filter: "all" });
  openMessage(id);
}

export const bring = (id: string) => view.set((s) => ({ cards: onTop(s.cards, id) }));

export const closeCard = (id: string) =>
  view.set((s) => ({ cards: without(s.cards, id), pinned: without(s.pinned, id) }));

export const togglePin = (id: string) =>
  view.set((s) => ({ pinned: s.pinned.includes(id) ? s.pinned.filter((c) => c !== id) : [...s.pinned, id] }));

/** Moves a mail to a folder of its account. The server gives the mail a new id there; taking the move back needs it. */
export async function moveTo(id: string, to: string) {
  const state = mail.get();
  const message = state.messages.find((m) => m.id === id);
  if (!message || message.folder === to) return;
  const list = visible(state, search.get().needle);
  const at = list.findIndex((m) => m.id === id);
  const next = list[at + 1] ?? list[at - 1];
  const moved = await mailChange(message.inlet, message.folder, message.uid, { folder: to });
  if (refused(moved)) return;
  const uid = moved.id ?? message.uid;
  // Gmail: the labels the mail had, which the undo puts back exactly.
  const labels = moved.labels;
  closeCard(id);
  await refresh();
  if (next && state.selected === id) openMessage(next.id);
  const role = roleOf(message.inlet, to);
  const said = role === "archive" ? "mail.toast.archived" : role === "trash" ? "mail.toast.inTrash" : "mail.toast.moved";
  let there = uid;
  let back = message.uid;
  notify(
    t(said),
    async () => {
      const result = await mailChange(message.inlet, to, there, labels ? { restoreLabels: labels } : { folder: message.folder });
      if (refused(result)) return;
      back = result.id ?? back;
      await refresh();
      const again = mail.get().messages.find((m) => m.inlet === message.inlet && m.uid === back);
      if (again) openMessage(again.id);
    },
    {
      redo: async () => {
        const result = await mailChange(message.inlet, message.folder, back, { folder: to });
        if (refused(result)) return;
        there = result.id ?? there;
        closeCard(id);
        await refresh();
      },
    },
  );
}

/** Moves a mail to the folder its account has for a role (archive, trash, spam, inbox). */
export function moveToRole(message: Message, role: FolderRole) {
  const target = data.get().folders[message.inlet]?.find((f) => f.role === role);
  if (target) void moveTo(message.id, target.id);
}

/** The folders a mail can be moved to: the account's own, not the ones Swift only lists. */
export const movable = (inlet: string) => folderViews(inlet).filter((f) => !f.id.startsWith("local:") && f.role !== "drafts");

export function compose(start: Partial<Draft> = {}) {
  const draft: Draft = { id: newId(), inlet: account().id, to: "", subject: "", html: "", attachments: [], ...start };
  view.set((s) => ({ drafts: [...s.drafts, draft], cards: [...s.cards, draft.id] }));
  return draft.id;
}

const escapeHtml = (text: string) => text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

/** SenderEngine / Draft refusal: a mail needs at least one recipient, in To, Cc or Bcc. */
export const hasRecipient = (draft: Pick<Draft, "to" | "cc" | "bcc">) => [draft.to, draft.cc, draft.bcc].some((raw) => splitAddresses(raw ?? "").length > 0);

/** An address list split at commas and semicolons outside quotes and angle brackets. */
function splitAddresses(raw: string): string[] {
  const parts: string[] = [];
  let current = "";
  let quoted = false;
  let angle = false;
  for (const char of raw) {
    if (char === '"') quoted = !quoted;
    else if (!quoted && char === "<") angle = true;
    else if (!quoted && char === ">") angle = false;
    if (!quoted && !angle && (char === "," || char === ";")) {
      parts.push(current);
      current = "";
    } else current += char;
  }
  parts.push(current);
  return parts.map((part) => part.trim()).filter(Boolean);
}

const emailOf = (raw: string) => addressOf(raw).trim().toLowerCase();

/** The words that already mark a subject as a reply or a forward come from the texts ("Re|AW|..."): such a subject is not prefixed again. */
const marked = (kind: "reply" | "forward", subject: string) => new RegExp(`^(${t(`mail.prefix.${kind}.known`)})\\s*:`, "i").test(subject);
const prefixed = (kind: "reply" | "forward", subject: string) => {
  const trimmed = subject.trim();
  return marked(kind, trimmed) ? trimmed : `${t(`mail.prefix.${kind}`)}: ${trimmed}`;
};

export async function reply(message: Message, mode: "reply" | "all" | "forward" = "reply") {
  await loadBody(message);
  const full = mail.get().messages.find((m) => m.id === message.id) ?? message;
  const quote = escapeHtml(full.body).replace(/\n/g, "<br>");
  const forward = mode === "forward";
  const own = data.get().accounts.find((a) => a.id === full.inlet)?.account.toLowerCase() ?? "";
  const fromOwn = (!!own && emailOf(full.fromRaw) === own) || hasRole(full, "sent");
  // The Reply-To address wins over From; a mail of one's own goes back to its recipients (InboxState.reply).
  const to = fromOwn ? full.to : full.replyTo || full.fromRaw;
  let cc: string | undefined;
  if (mode === "all") {
    const taken = new Set([...splitAddresses(to).map(emailOf), own]);
    const others = splitAddresses([full.fromRaw, full.to, full.cc].join(",")).filter((a) => !taken.has(emailOf(a)));
    const unique = others.filter((a, at) => others.findIndex((b) => emailOf(b) === emailOf(a)) === at);
    cc = unique.length ? unique.join(", ") : undefined;
  }
  compose({
    inlet: full.inlet,
    to: forward ? "" : to,
    ...(cc ? { cc } : {}),
    subject: prefixed(forward ? "forward" : "reply", full.subject),
    html: `<p><br></p><blockquote>${t("mail.quote.wrote", escapeHtml(full.from))}<br>${quote}</blockquote>`,
    attachments: forward ? full.attachments.filter((a) => !a.dataUrl) : [],
  });
}

export const editDraft = (id: string, next: Partial<Draft>) => view.set((s) => ({ drafts: patch(s.drafts, id, next) }));

export async function attach(id: string, files: File[]) {
  const kept = await Promise.all(files.map(keepFile));
  const draft = mail.get().drafts.find((d) => d.id === id);
  if (draft) editDraft(id, { attachments: [...draft.attachments, ...kept] });
  else kept.forEach((file) => void dropFile(file.id));
}

export function discard(id: string) {
  const draft = mail.get().drafts.find((d) => d.id === id);
  if (!draft) return;
  closeCard(id);
  view.set((s) => ({ drafts: s.drafts.filter((d) => d.id !== id) }));
  notify(t("mail.entwurfVerworfen"), () => view.set((s) => ({ drafts: [...s.drafts, draft], cards: [...s.cards, draft.id] })), {
    redo: () => {
      closeCard(id);
      view.set((s) => ({ drafts: s.drafts.filter((d) => d.id !== id) }));
    },
  });
}

/** The mail's HTML without the event attributes of its tags, before it is parsed: parsing them would log a policy violation of the page for each one. Only tags are touched, never the text between them. */
export const withoutHandlers = (html: string) =>
  html.replace(/<[a-z][^<>]*>/gi, (tag) => tag.replace(/\s+on[a-z]+\s*=\s*("[^"]*"|'[^']*'|[^\s>]+)/gi, ""));

export function plainText(html: string) {
  const marked = withoutHandlers(html).replace(/<br\s*\/?>|<\/(p|div|li|blockquote)>/g, "$&\n");
  const document = new DOMParser().parseFromString(marked, "text/html");
  // What is not shown to a reader (scripts, styles, the head, templates, the fallback of scripts) is not text.
  document.querySelectorAll("script, style, head, template, noscript").forEach((element) => element.remove());
  return document.body.textContent?.trim() ?? "";
}

/** Sends a draft. In the app the mail is held for the undo time and then goes out; the sample world files it under sent. A refusal leaves the draft open. */
export async function send(id: string) {
  const draft = mail.get().drafts.find((d) => d.id === id);
  if (!draft) return;
  if (!hasRecipient(draft)) return void notify(t("mail.toast.recipientMissing"));
  const inlet = draft.inlet ?? account().id;
  const from = `${senderName(inlet)} <${mail.get().accounts.find((a) => a.id === inlet)?.account ?? ""}>`;
  const seconds = undoSeconds(settings.get().undoSend);
  const result = await mailSend(
    inlet,
    {
      from,
      to: draft.to,
      cc: draft.cc,
      bcc: draft.bcc,
      subject: draft.subject,
      text: plainText(draft.html),
      html: draft.html,
      attachments: draft.attachments.map((a) => ({ id: a.id, filename: a.name, mimeType: a.type, sizeBytes: a.size })),
    },
    seconds,
  );
  if (refused(result)) return;
  // The mail went out; a copy that could not be filed is its own notice and no reason to send again.
  if (result.copyFailed) fail(t("mail.app.copyFailed", t(result.copyFailed.key, ...result.copyFailed.args)));
  const { folder, id: uid } = result.sent ?? { folder: "", id: result.held ?? "" };
  if (!uid) return;
  closeCard(id);
  view.set((s) => ({ drafts: s.drafts.filter((d) => d.id !== id) }));
  await refresh();
  const takeBack = async () => {
    await mailUnsend(inlet, folder, uid);
    await refresh();
    view.set((s) => ({ drafts: [...s.drafts, draft], cards: [...s.cards, draft.id] }));
  };
  notify(t("mail.inGesendetAbgelegtBeispielpostfach"), seconds ? takeBack : undefined, {
    seconds: seconds || 3,
    action: t("mail.action.undoSend"),
    // Sending again files its own step, so this one is not kept.
    redo: async () => (await send(id), false),
  });
}

/** Checkout to mail: a new mail with the pieces as a list. */
export function composeMaterialList(pieces: Piece[]) {
  const lines = pieces.map((p) => `<li>${escapeHtml(`${p.amount} ${p.unit} · ${p.title}`)}</li>`).join("");
  compose({ subject: t("mail.materialList"), html: `<p><br></p><ul>${lines}</ul>` });
  go("mail");
}

// A mail that was held for the undo time went out, or did not: the page hears it from the main process.
onMailSendDone(({ failure, copyFailure }) => {
  if (failure) fail(t("mail.app.sendFailed", t(failure.key, ...failure.args)));
  else {
    if (copyFailure) fail(t("mail.app.copyFailed", t(copyFailure.key, ...copyFailure.args)));
    void refresh();
  }
});
