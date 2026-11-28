import world from "@world/workshop.json";
import type { StoredFile } from "../../core/files";
import { dropFile, keepFile } from "../../core/files";
import { notify } from "../../core/notices";
import { createStore, newId, patch } from "../../core/store";
import { t } from "../../core/texts";
import { settings, undoSeconds } from "../settings/model";

export type Message = {
  id: string;
  folder: string;
  from: string;
  address: string;
  to: string;
  subject: string;
  snippet: string;
  body: string;
  at: string;
  unread: boolean;
  flagged: boolean;
  attachments: StoredFile[];
  projectId?: string;
};
export type Draft = {
  id: string;
  to: string;
  cc?: string;
  bcc?: string;
  subject: string;
  html: string;
  attachments: StoredFile[];
};
export type Filter = "all" | "unread" | "flagged" | "attachments";

export const NOW = new Date(world.now);
export const ACCOUNT = world.mail.accounts[0];

export const FOLDERS = [
  { id: "INBOX", name: t("mail.role.inbox"), icon: "inbox", empty: "inbox" },
  { id: "Sent", name: t("mail.role.sent"), icon: "sent", empty: "sent" },
  { id: "Drafts", name: t("mail.role.drafts"), icon: "docText", empty: "drafts" },
  { id: "Archive", name: t("mail.role.archive"), icon: "archive", empty: "archive" },
  { id: "Junk", name: t("mail.role.spam"), icon: "junk", empty: "spam" },
  { id: "Trash", name: t("mail.role.trash"), icon: "trash", empty: "trash" },
  { id: "Rechnungen", name: t("mail.rechnungen"), icon: "tag", empty: "label" },
  { id: "Lieferanten", name: t("mail.lieferanten"), icon: "tag", empty: "label" },
] as const;

type Raw = {
  id: string;
  subject: string;
  from: string;
  fromRaw: string;
  toRaw: string;
  snippet: string;
  receivedAt: string;
  flags: string[];
  attachments?: { id: string; filename: string; mimeType: string; sizeBytes: number }[];
  body?: { text: string };
};

const sample: Message[] = (world.mail.messages as Raw[]).map((raw) => ({
  id: raw.id,
  folder: "INBOX",
  from: raw.from,
  address: /<(.*)>/.exec(raw.fromRaw)?.[1] ?? raw.fromRaw,
  to: raw.toRaw,
  subject: raw.subject,
  snippet: raw.snippet,
  body: raw.body?.text ?? raw.snippet,
  at: raw.receivedAt,
  unread: !raw.flags.includes("seen"),
  flagged: raw.flags.includes("flagged"),
  attachments: (raw.attachments ?? []).map((a) => ({
    id: a.id,
    name: a.filename,
    size: a.sizeBytes,
    type: a.mimeType,
  })),
}));

export const mail = createStore("mail", {
  folder: "INBOX",
  selected: "h1",
  cards: ["h1"] as string[],
  pinned: [] as string[],
  messages: sample,
  drafts: [] as Draft[],
  filter: "all" as Filter,
  tiles: false,
});
export type MailState = ReturnType<typeof mail.get>;

export const search = createStore("mail-search", { open: false, needle: "" });

export function visible(state: MailState, needle = ""): Message[] {
  const wanted = needle.trim().toLowerCase();
  const passes = (m: Message) =>
    state.filter === "all" ||
    (state.filter === "unread" ? m.unread : state.filter === "flagged" ? m.flagged : m.attachments.length > 0);
  return state.messages
    .filter((m) => m.folder === state.folder && passes(m))
    .filter((m) => !wanted || [m.from, m.subject, m.body].some((text) => text.toLowerCase().includes(wanted)))
    .sort((a, b) => b.at.localeCompare(a.at));
}

export const unread = (state: MailState, folder: string) =>
  state.messages.filter((m) => m.folder === folder && m.unread).length;

export const change = (id: string, next: Partial<Message>) =>
  mail.set((state) => ({ messages: patch(state.messages, id, next) }));

/** A newly opened card replaces the unpinned one; drafts and pinned cards stay. */
const stacked = (state: MailState, id: string) => [
  ...state.cards.filter((c) => c !== id && (state.pinned.includes(c) || state.drafts.some((d) => d.id === c))),
  id,
];

export function openMessage(id: string) {
  mail.set((state) => ({ selected: id, cards: stacked(state, id) }));
  change(id, { unread: false });
}

export function showMessage(id: string) {
  const message = mail.get().messages.find((m) => m.id === id);
  if (!message) return;
  mail.set({ folder: message.folder, filter: "all" });
  openMessage(id);
}

export const bring = (id: string) => mail.set((s) => ({ cards: [...s.cards.filter((c) => c !== id), id] }));

export const closeCard = (id: string) =>
  mail.set((s) => ({ cards: s.cards.filter((c) => c !== id), pinned: s.pinned.filter((c) => c !== id) }));

export const togglePin = (id: string) =>
  mail.set((s) => ({ pinned: s.pinned.includes(id) ? s.pinned.filter((c) => c !== id) : [...s.pinned, id] }));

/** The folders a message can be moved to. */
export type FolderCode = Exclude<(typeof FOLDERS)[number]["id"], "Drafts">;

export function move(id: string, folder: FolderCode) {
  const state = mail.get();
  const message = state.messages.find((m) => m.id === id);
  if (!message || message.folder === folder) return;
  const list = visible(state, search.get().needle);
  const at = list.findIndex((m) => m.id === id);
  const next = list[at + 1] ?? list[at - 1];
  change(id, { folder });
  closeCard(id);
  if (next && state.selected === id) openMessage(next.id);
  const said =
    folder === "Archive" ? "mail.toast.archived" : folder === "Trash" ? "mail.toast.inTrash" : "mail.toast.moved";
  notify(t(said), () => {
    change(id, { folder: message.folder });
    openMessage(id);
  });
}

export function compose(start: Partial<Draft> = {}) {
  const draft: Draft = { id: newId(), to: "", subject: "", html: "", attachments: [], ...start };
  mail.set((s) => ({ drafts: [...s.drafts, draft], cards: [...s.cards, draft.id] }));
  return draft.id;
}

export const escapeHtml = (text: string) => text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

export function reply(message: Message, forward = false) {
  const quote = escapeHtml(message.body).replace(/\n/g, "<br>");
  compose({
    to: forward ? "" : message.address,
    subject: `${forward ? t("mail.prefix.forward") : t("mail.prefix.reply")}: ${message.subject.replace(/^(Re|Fwd): /, "")}`,
    html: `<p><br></p><blockquote>${t("mail.quote.wrote", escapeHtml(message.from))}<br>${quote}</blockquote>`,
    attachments: forward ? message.attachments : [],
  });
}

export const editDraft = (id: string, next: Partial<Draft>) => mail.set((s) => ({ drafts: patch(s.drafts, id, next) }));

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
  mail.set((s) => ({ drafts: s.drafts.filter((d) => d.id !== id) }));
  notify(t("mail.entwurfVerworfen"), () => mail.set((s) => ({ drafts: [...s.drafts, draft], cards: [...s.cards, draft.id] })));
}

export function plainText(html: string) {
  const marked = html.replace(/<br\s*\/?>|<\/(p|div|li|blockquote)>/g, "$&\n");
  return new DOMParser().parseFromString(marked, "text/html").body.textContent?.trim() ?? "";
}

/** No server is connected yet: sending files the message under „Gesendet“. */
export function send(id: string) {
  const draft = mail.get().drafts.find((d) => d.id === id);
  if (!draft) return;
  if (!draft.to.trim()) return void notify(t("mail.toast.recipientMissing"));
  const body = plainText(draft.html);
  const sent: Message = {
    id: newId(),
    folder: "Sent",
    from: settings.get().profile.name,
    address: ACCOUNT.account,
    to: draft.to,
    subject: draft.subject,
    snippet: body.slice(0, 120),
    body,
    at: new Date().toISOString(),
    unread: false,
    flagged: false,
    attachments: draft.attachments,
  };
  closeCard(id);
  mail.set((s) => ({ drafts: s.drafts.filter((d) => d.id !== id), messages: [...s.messages, sent] }));
  const seconds = undoSeconds(settings.get().undoSend);
  const takeBack = () =>
    mail.set((s) => ({
      messages: s.messages.filter((m) => m.id !== sent.id),
      drafts: [...s.drafts, draft],
      cards: [...s.cards, draft.id],
    }));
  notify(t("mail.inGesendetAbgelegtBeispielpostfach"), seconds ? takeBack : undefined, {
    seconds: seconds || 3,
    action: t("mail.action.undoSend"),
  });
}
