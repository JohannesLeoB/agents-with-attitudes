// What the main process (connectors) and the renderer exchange about the service connections.
import type { Failure } from './basics'

/** A field the user enters for a connection; secret ones are never handed back to the renderer. */
export type ConnectorField = { id: string; secret: boolean; optional?: boolean }

export type ConnectorStatus = 'connected' | 'failed' | 'notSet'

/** One connection as Settings shows it: its fields (the text values of the plain ones, which secret ones are filled), the last check, and whether a key from the Swift app's Keychain can be taken over. */
export type ConnectorState = {
  id: string
  fields: ConnectorField[]
  values: Record<string, string>
  filled: string[]
  status: ConnectorStatus
  account?: string
  failure?: Failure['error']
  /** The Swift app's Keychain holds values for this connection (macOS only). */
  keychain: boolean
  /** The connection signs in in the browser (OAuth) and holds a grant. */
  browser?: boolean
}

export type ConnectorReply<T> = { value: T } | Failure

/** A task of a ClickUp list. `due` is epoch milliseconds. */
export type ClickUpTask = { id: string; name: string; status: string; statusType: string; due?: number; assignee?: string; urgent: boolean; url?: string; milestone: boolean }
export type ClickUpList = { id: string; name: string; place: string }
/** A status of a list, with ClickUp's type for it: open, custom, done or closed. */
export type ClickUpStatus = { status: string; type: string }
export type ClickUpMember = { id: string; username: string }

export type ClockodoEntry = { id: number; customer: number; project?: number; service: number; text: string; start: string; seconds: number; billable: boolean }
export type ClockodoChoice = { id: number; name: string; customer?: number }
export type ClockodoChoices = { customers: ClockodoChoice[]; projects: ClockodoChoice[]; services: ClockodoChoice[] }

export type CalendarEvent = { id: string; title: string; start?: string; end?: string; allDay: boolean; location?: string; calendar: string; link?: string }
export type PeopleContact = { id: string; name: string; email?: string; phone?: string; organization?: string }
export type DriveEntry = { id: string; name: string; mimeType: string; folder: boolean; modified?: string; link?: string; size?: number }

export type AirtableRecord = { id: string; fields: Record<string, unknown> }
export type AirtableSpace = { id: string; name: string; permissionLevel?: string }

export type SevdeskContact = { id: string; name: string; customerNumber?: string }
export type SevdeskOrder = { id: string; number?: string; type: string; status: string; net: number; tax: number; gross: number; contact?: string; note?: string; header?: string }
export type OfferPosition = { label: string; amountNet: number }
export type OfferDraft = { customer: string; title: string; positions: OfferPosition[] }
