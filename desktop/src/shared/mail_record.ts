// What the main process (and the browser's sample adapter) hand the Mail area: the Swift app's cached mail, read the way MailboxStore reads it.
// Every mail_* table is keyed by `inlet`, the connector id of the account.

/** A connector that can carry mail: its capabilities hold `mail` (ConnectorsState.configured(for: .mail)). */
/** `title` is the name the user chose for the mailbox (settings.mailbox.name.<inlet>) when there is one, else the connector's title; `chosen` is that chosen name alone, which also names the sender. */
export type MailAccount = { id: string; provider: string; title: string; account: string; chosen: string }

/** FolderRole, as Swift stores it in mail_folder.role. */
export type FolderRole = 'inbox' | 'sent' | 'drafts' | 'trash' | 'spam' | 'archive' | 'starred' | 'outbox' | 'later' | 'all' | 'other'

/** One mail_folder row (ordered by position), or one of the local folders Swift adds: starred, later and outbox are not in mail_folder. */
export type MailFolder = { id: string; name: string; role: FolderRole; position: number; unseen: number }

export type MailAttachment = { id: string; filename: string; mimeType: string; sizeBytes: number }

/** One mail_message row as the list shows it. `receivedAt` is epoch seconds; `flags` is the comma text split. */
export type MailMessage = {
  inlet: string
  folder: string
  id: string
  subject: string
  /** The display name (column `sender`). */
  sender: string
  fromRaw: string
  toRaw: string
  ccRaw: string
  bccRaw: string
  replyToRaw: string
  snippet: string
  receivedAt: number | null
  flags: string[]
  seen: boolean
  attachments: MailAttachment[]
}

export type MailPage = { messages: MailMessage[]; more: boolean }

/** mail_body of one message (it exists only for cached ones) and the paths of its stored attachments (mail_attachment_file), by attachment id.
 *  `images` are the inline images by content id (data URLs, as Swift stores them); `attachments` are the ones the body lists besides the message row's. */
export type MailBody = { text: string | null; html: string | null; images: Record<string, string>; attachments: MailAttachment[]; files: Record<string, string> }

/** The folders Swift keeps only in the app (Folder.starredID, laterID, outboxID). */
export const starredFolder = 'local:starred'
export const laterFolder = 'local:later'
export const outboxFolder = 'local:outbox'

/** The address inside "Name <address>", or the whole text. */
export const addressOf = (raw: string) => /<(.*)>/.exec(raw)?.[1] ?? raw
