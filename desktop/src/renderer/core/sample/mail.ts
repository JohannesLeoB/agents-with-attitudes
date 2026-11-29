// The mail in a plain browser: the same calls as desktop/src/main/mail.ts, run on the sample world in acceptance/world, kept in IndexedDB.
// Only the bridge imports this. Unlike the app, the sample world takes writes: moves, flags, read marks and sent mail change what it keeps.
import { get, set } from "idb-keyval";
import world from "@world/workshop.json";
import type { MailBody, MailFolder, MailMessage, MailPage } from "../../../shared/mail_record";
import { newId } from "../store";

type Kept = { messages: MailMessage[]; bodies: Record<string, string>; html?: Record<string, string> };

type Raw = {
  id: string;
  subject: string;
  from: string;
  fromRaw: string;
  toRaw: string;
  ccRaw?: string;
  bccRaw?: string;
  replyToRaw?: string;
  snippet: string;
  receivedAt: string;
  flags: string[];
  attachments?: { id: string; filename: string; mimeType: string; sizeBytes: number }[];
  body?: { text: string; html?: string };
};

const inlet = world.mail.accounts[0].id;
const inboxId = world.mail.folders.find((f) => f.role === "inbox")!.id;

const seed = (): Kept => ({
  messages: (world.mail.messages as Raw[]).map((raw) => ({
    inlet,
    folder: inboxId,
    id: raw.id,
    subject: raw.subject,
    sender: raw.from,
    fromRaw: raw.fromRaw,
    toRaw: raw.toRaw,
    ccRaw: raw.ccRaw ?? "",
    bccRaw: raw.bccRaw ?? "",
    replyToRaw: raw.replyToRaw ?? "",
    snippet: raw.snippet,
    receivedAt: Date.parse(raw.receivedAt) / 1000,
    flags: raw.flags,
    seen: raw.flags.includes("seen"),
    attachments: raw.attachments ?? [],
  })),
  bodies: Object.fromEntries((world.mail.messages as Raw[]).flatMap((raw) => (raw.body ? [[raw.id, raw.body.text]] : []))),
  html: Object.fromEntries((world.mail.messages as Raw[]).flatMap((raw) => (raw.body?.html ? [[raw.id, raw.body.html]] : []))),
});

let loaded: Promise<Kept> | undefined;
const kept = () => (loaded ??= get<Kept>("mail-world").then((saved) => saved ?? seed()));
const save = async (held: Kept) => void (await set("mail-world", held));

export async function accounts() {
  const { id, provider, title, account } = world.mail.accounts[0];
  return { accounts: [{ id, provider, title, account, chosen: "" }], now: world.now };
}

export async function folders(wanted: string): Promise<MailFolder[]> {
  if (wanted !== inlet) return [];
  const { messages } = await kept();
  const order = ["inbox", "sent", "drafts", "archive", "spam", "trash", "other"];
  const ranked = [...world.mail.folders].sort((a, b) => order.indexOf(a.role) - order.indexOf(b.role));
  return ranked.map((folder, position) => ({
    id: folder.id,
    name: folder.name,
    role: folder.role as MailFolder["role"],
    position,
    unseen: messages.filter((m) => m.folder === folder.id && !m.seen).length,
  }));
}

export async function messages(wanted: string, folder: string, offset: number, limit: number): Promise<MailPage> {
  const rows = (await kept()).messages
    .filter((m) => m.inlet === wanted && m.folder === folder)
    .sort((a, b) => (b.receivedAt ?? 0) - (a.receivedAt ?? 0) || b.id.localeCompare(a.id));
  return structuredClone({ messages: rows.slice(offset, offset + limit), more: offset + limit < rows.length });
}

export async function body(_wanted: string, id: string): Promise<MailBody> {
  const held = await kept();
  return { text: held.bodies[id] ?? null, html: held.html?.[id] ?? null, images: {}, attachments: [], files: {} };
}

/** Marks a message read or flagged, or moves it to another folder. */
export async function change(wanted: string, folder: string, id: string, next: { seen?: boolean; flagged?: boolean; folder?: string }) {
  const held = await kept();
  const message = held.messages.find((m) => m.inlet === wanted && m.folder === folder && m.id === id);
  if (!message) return {};
  if (next.seen !== undefined) {
    message.seen = next.seen;
    message.flags = next.seen ? [...new Set([...message.flags, "seen"])] : message.flags.filter((f) => f !== "seen");
  }
  if (next.flagged !== undefined)
    message.flags = next.flagged ? [...new Set([...message.flags, "flagged"])] : message.flags.filter((f) => f !== "flagged");
  if (next.folder !== undefined) message.folder = next.folder;
  await save(held);
  return {};
}

/** Files a sent message under the sent folder: no server is connected. */
export async function send(wanted: string, mail: { from: string; to: string; cc?: string; bcc?: string; subject: string; text: string; attachments: MailMessage["attachments"] }) {
  const held = await kept();
  const id = newId();
  const sent = world.mail.folders.find((f) => f.role === "sent")!;
  held.messages.push({
    inlet: wanted,
    folder: sent.id,
    id,
    subject: mail.subject,
    sender: mail.from,
    fromRaw: mail.from,
    toRaw: mail.to,
    ccRaw: mail.cc ?? "",
    bccRaw: mail.bcc ?? "",
    replyToRaw: "",
    snippet: mail.text.slice(0, 120),
    receivedAt: Date.now() / 1000,
    flags: ["seen"],
    seen: true,
    attachments: mail.attachments,
  });
  held.bodies[id] = mail.text;
  await save(held);
  return { sent: { folder: sent.id, id } };
}

export async function unsend(wanted: string, folder: string, id: string) {
  const held = await kept();
  held.messages = held.messages.filter((m) => !(m.inlet === wanted && m.folder === folder && m.id === id));
  delete held.bodies[id];
  await save(held);
  return {};
}
