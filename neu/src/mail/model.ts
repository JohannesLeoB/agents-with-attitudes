import world from "../shell/world.json";
import { createStore, notify } from "../shell/store";
import { t } from "../design/text";
import { settings } from "../settings/model";

export type Attachment = { name: string; size: number };
export type Message = {
  id: string; folder: string; from: string; address: string; to: string; subject: string; snippet: string; body: string;
  at: string; unread: boolean; flagged: boolean; attachments: Attachment[];
};
export type Draft = { id: string; to: string; cc?: string; bcc?: string; subject: string; html: string; attachments: Attachment[] };
export type Filter = "all" | "unread" | "flagged" | "attachments";

export const NOW = new Date(world.now);
export const ACCOUNT = world.mail.accounts[0];

type Raw = {
  id: string; subject: string; from: string; fromRaw: string; toRaw: string; snippet: string; receivedAt: string; flags: string[];
  attachments?: { filename: string; sizeBytes: number }[]; body?: { text: string };
};

const seed: Message[] = (world.mail.messages as Raw[]).map(m => ({
  id: m.id, folder: "INBOX", from: m.from, address: /<(.*)>/.exec(m.fromRaw)?.[1] ?? m.fromRaw, to: m.toRaw, subject: m.subject,
  snippet: m.snippet, body: m.body?.text ?? m.snippet, at: m.receivedAt, unread: !m.flags.includes("seen"),
  flagged: m.flags.includes("flagged"), attachments: (m.attachments ?? []).map(a => ({ name: a.filename, size: a.sizeBytes })),
}));

export const mail = createStore("mail", {
  folder: "INBOX", selected: "h1", cards: ["h1"] as string[], pinned: [] as string[], messages: seed, drafts: [] as Draft[],
  query: "", searching: false, filter: "all" as Filter, tiles: false,
});

type State = ReturnType<typeof mail.get>;

export function visible(s: State): Message[] {
  const needle = s.query.trim().toLowerCase();
  return s.messages
    .filter(m => m.folder === s.folder)
    .filter(m => s.filter === "all" || (s.filter === "unread" ? m.unread : s.filter === "flagged" ? m.flagged : m.attachments.length > 0))
    .filter(m => !needle || [m.from, m.subject, m.body].some(x => x.toLowerCase().includes(needle)))
    .sort((a, b) => b.at.localeCompare(a.at));
}

export const unread = (s: State, folder: string) => s.messages.filter(m => m.folder === folder && m.unread).length;

const patch = (id: string, part: Partial<Message>) => mail.set(s => ({ messages: s.messages.map(m => m.id === id ? { ...m, ...part } : m) }));

const stacked = (s: State, id: string) => {
  const kept = s.cards.filter(c => c !== id && (s.pinned.includes(c) || s.drafts.some(d => d.id === c)));
  return [...kept, id];
};

export function openMessage(id: string) {
  mail.set(s => ({ selected: id, cards: stacked(s, id) }));
  patch(id, { unread: false });
}

export const bring = (id: string) => mail.set(s => ({ cards: [...s.cards.filter(c => c !== id), id] }));
export const closeCard = (id: string) => mail.set(s => ({ cards: s.cards.filter(c => c !== id), pinned: s.pinned.filter(c => c !== id) }));
export const togglePin = (id: string) => mail.set(s => ({ pinned: s.pinned.includes(id) ? s.pinned.filter(c => c !== id) : [...s.pinned, id] }));
export const toggleFlag = (m: Message) => patch(m.id, { flagged: !m.flagged });
export const toggleUnread = (m: Message) => patch(m.id, { unread: !m.unread });

export function move(id: string, folder: string) {
  const s = mail.get();
  const message = s.messages.find(m => m.id === id);
  if (!message || message.folder === folder) return;
  const list = visible(s);
  const next = list[list.findIndex(m => m.id === id) + 1] ?? list[list.findIndex(m => m.id === id) - 1];
  patch(id, { folder });
  closeCard(id);
  if (next && s.selected === id) openMessage(next.id);
  notify(t(folder === "Archive" ? "mail.toast.archived" : folder === "Trash" ? "mail.toast.inTrash" : "mail.toast.moved"), () => {
    patch(id, { folder: message.folder });
    openMessage(id);
  });
}

export function compose(start: Partial<Draft> = {}) {
  const draft: Draft = { id: `d${Date.now()}`, to: "", subject: "", html: "", attachments: [], ...start };
  mail.set(s => ({ drafts: [...s.drafts, draft], cards: [...s.cards, draft.id] }));
}

export function reply(m: Message, forward = false) {
  const quote = m.body.split("\n").map(line => line.replace(/&/g, "&amp;").replace(/</g, "&lt;")).join("<br>");
  const who = m.from.replace(/&/g, "&amp;").replace(/</g, "&lt;");
  compose({
    to: forward ? "" : m.address,
    subject: `${forward ? "Fwd" : "Re"}: ${m.subject.replace(/^(Re|Fwd): /, "")}`,
    html: `<p><br></p><blockquote>${who} schrieb:<br>${quote}</blockquote>`,
    attachments: forward ? m.attachments : [],
  });
}

export const editDraft = (id: string, part: Partial<Draft>) => mail.set(s => ({ drafts: s.drafts.map(d => d.id === id ? { ...d, ...part } : d) }));

export function discard(id: string) {
  const draft = mail.get().drafts.find(d => d.id === id);
  if (!draft) return;
  closeCard(id);
  mail.set(s => ({ drafts: s.drafts.filter(d => d.id !== id) }));
  notify("Entwurf verworfen", () => mail.set(s => ({ drafts: [...s.drafts, draft], cards: [...s.cards, id] })));
}

export function send(id: string) {
  const draft = mail.get().drafts.find(d => d.id === id);
  if (!draft) return;
  if (!draft.to.trim()) return notify(t("mail.toast.recipientMissing"));
  const text = new DOMParser().parseFromString(draft.html.replace(/<br>|<\/p>|<\/div>/g, "$&\n"), "text/html").body.textContent ?? "";
  const sent: Message = {
    id: `s${Date.now()}`, folder: "Sent", from: settings.get().profile.name, address: ACCOUNT.account, to: draft.to,
    subject: draft.subject, snippet: text.slice(0, 120), body: text, at: NOW.toISOString(), unread: false, flagged: false, attachments: draft.attachments,
  };
  closeCard(id);
  mail.set(s => ({ drafts: s.drafts.filter(d => d.id !== id), messages: [...s.messages, sent] }));
  const seconds = Number(settings.get().undoSend);
  notify("In „Gesendet“ abgelegt (Beispielpostfach)", seconds ? () => {
    mail.set(s => ({ messages: s.messages.filter(m => m.id !== sent.id), drafts: [...s.drafts, draft], cards: [...s.cards, id] }));
  } : undefined, seconds || 3, "Widerrufen");
}
